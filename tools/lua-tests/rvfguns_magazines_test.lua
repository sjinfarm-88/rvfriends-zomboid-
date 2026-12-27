local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded, handlers = {}, {}
function require(name)
    if not name:find("^RVFGuns/") then return true end
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end
Events = setmetatable({}, { __index = function(_, event)
    return { Add = function(handler) handlers[event] = handler end }
end })
function instanceof(object, class) return object.class == class end

local SIZES = { ["Base.556Clip"] = 30, ["RVFGuns.Mag_STANAG_20"] = 20 }
local function newMagazine(fullType, rounds)
    return {
        getFullType = function() return fullType end,
        getCurrentAmmoCount = function() return rounds end,
        getMaxAmmo = function() return SIZES[fullType] end,
    }
end

local carried = {}
local function newGun(fullType, magazineType)
    local gun = { class = "HandWeapon", modData = nil, clip = false, kind = magazineType, ammo = 0, max = SIZES[magazineType] or 15 }
    function gun:getFullType() return fullType end
    function gun:hasModData() return self.modData ~= nil end
    function gun:getModData() self.modData = self.modData or {} return self.modData end
    function gun:isContainsClip() return self.clip end
    function gun:getMagazineType() return self.kind end
    function gun:setMagazineType(kind) self.kind = kind end
    function gun:setMaxAmmo(max) self.max = max end
    function gun:getBestMagazine()
        local best
        for _, magazine in ipairs(carried) do
            if magazine:getFullType() == self.kind and (not best or magazine:getCurrentAmmoCount() > best:getCurrentAmmoCount()) then best = magazine end
        end
        return best
    end
    return gun
end

local cameOut
ISInsertMagazine = {
    loadAmmo = function(self) self.gun.clip, self.gun.ammo = true, self.magazine:getCurrentAmmoCount() end,
    start = function() end,
    serverStart = function() end,
}
ISEjectMagazine = { start = function() end, serverStart = function() end, unloadAmmo = function(self) cameOut, self.gun.clip = self.gun:getMagazineType(), false end }
local seen
ISReloadWeaponAction = {
    ReloadBestMagazine = function(player, gun) seen = gun:getBestMagazine(player) end,
    BeginAutomaticReload = function(player, gun) seen = gun:getBestMagazine(player) end,
}
ISFirearmRadialMenu = { fillMenu = function(self) seen = self.gun:getBestMagazine() end, getWeapon = function(self) return self.gun end }
local matches
ISInventoryPaneContextMenu = {
    doReloadMenuForWeapon = function(player, gun) seen = gun:getBestMagazine(player) end,
    doReloadMenuForMagazine = function(player, magazine)
        matches = player:getInventory():getItemsFromCategory():get(0):getMagazineType() == magazine:getFullType()
    end,
}
ISToolTipInv = { render = function(self) seen = self.item.max end }
local Magazines = require("RVFGuns/Magazines")
dofile(LUA .. "client/RVFGuns_Magazines.lua")

-- Another mod's own versions, put in place after ours were loaded.
ISInsertMagazine.loadAmmo = function(self) self.gun.clip, self.gun.ammo = true, self.magazine:getCurrentAmmoCount() end
ISEjectMagazine.unloadAmmo = function(self) cameOut, self.gun.clip = self.gun:getMagazineType(), false end
local function insert(gun, magazine)
    local action = { gun = gun, magazine = magazine }
    ISInsertMagazine.serverStart(action)
    ISInsertMagazine.loadAmmo(action)
end
local function eject(gun)
    ISEjectMagazine.start({ gun = gun })
    ISEjectMagazine.unloadAmmo({ gun = gun })
end

local gun = newGun("RVFGuns.M16A1", "RVFGuns.Mag_STANAG_20")
local player = { getInventory = function()
    return { getItemsFromCategory = function() return { size = function() return 1 end, get = function() return gun end } end }
end }
local short, long = newMagazine("RVFGuns.Mag_STANAG_20", 12), newMagazine("Base.556Clip", 25)

carried = { short, long }
ISReloadWeaponAction.ReloadBestMagazine(player, gun)
check("a reload takes the fuller magazine, whichever kind it is", seen == long)
carried = { newMagazine("RVFGuns.Mag_STANAG_20", 0), newMagazine("Base.556Clip", 0) }
ISInventoryPaneContextMenu.doReloadMenuForWeapon(player, gun)
check("of two empty ones the larger", seen == carried[2])
carried = { short }
ISFirearmRadialMenu.fillMenu({ gun = gun, character = player, getWeapon = ISFirearmRadialMenu.getWeapon })
check("the wheel shows the kind that is carried", seen == short)
ISInventoryPaneContextMenu.doReloadMenuForMagazine(player, long)
check("a magazine's own menu offers the gun", matches)

insert(gun, long)
check("the gun now holds thirty", gun.max == 30 and gun.ammo == 25)
gun.kind, gun.max = "RVFGuns.Mag_STANAG_20", 20
handlers.OnCreatePlayer(0, { getPrimaryHandItem = function() return gun end })
check("and still does after a save is loaded", gun.kind == "Base.556Clip" and gun.max == 30)
gun.kind, gun.max = "RVFGuns.Mag_STANAG_20", 20
ISToolTipInv.render({ item = gun })
check("one on the back shows the right size as well", seen == 30)
ISToolTipInv.render({ item = { class = "Food", max = 1 } })
check("other things show as before", seen == 1)
carried = { short }
ISReloadWeaponAction.BeginAutomaticReload(player, gun)
check("looking for the next magazine leaves the one in the gun alone", seen == short and gun.kind == "Base.556Clip")
gun.kind = "RVFGuns.Mag_STANAG_20"
eject(gun)
check("the magazine that went in comes out", cameOut == "Base.556Clip")

local found = newGun("RVFGuns.AR15", "RVFGuns.Mag_STANAG_20")
found.clip = true
eject(found)
check("a found gun gives the magazine it is found with", cameOut == "RVFGuns.Mag_STANAG_20")

local friends = newGun("Base.AssaultRifle", "Base.556Clip")
ISInsertMagazine.start({ gun = friends, magazine = short })
check("a player on a server sees the new size too", friends.max == 20)

local pistol = newGun("Base.Pistol", "Base.9mmClip")
Magazines.choose(player, pistol)
Magazines.fit(pistol)
Magazines.remember(pistol, "Base.556Clip")
check("other guns are left alone", pistol.kind == "Base.9mmClip" and pistol.max == 15 and not pistol:hasModData())

print(failed == 0 and "RVF Guns magazines: all passed" or ("RVF Guns magazines: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
