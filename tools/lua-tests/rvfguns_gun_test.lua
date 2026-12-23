local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded = {}
function require(name)
    if name:find("^TimedActions/") then return true end
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end

local handlers = {}
Events = setmetatable({}, { __index = function(_, event)
    return { Add = function(handler) handlers[event] = handler end }
end })

local onServer, roll, sent, synced = true, 1, {}, 0
function isClient() return false end
function isServer() return onServer end
function instanceof(object, class) return object.class == class end
function ZombRandFloat() return roll end
function sendServerCommand(module, command, args) sent[#sent + 1] = { module = module, command = command, args = args } end
function syncItemFields() synced = synced + 1 end
function syncHandWeaponFields() end
SandboxVars = { RVFGuns = { Jams = 2 } }

local function newGun(fullType)
    local gun = { modData = {}, condition = 10, index = 7, hitChance = 50, ammo = 0, clip = false, chambered = false, jammed = false }
    function gun:getFullType() return fullType end
    function gun:getID() return 42 end
    function gun:hasModData() for _ in pairs(self.modData) do return true end return false end
    function gun:getModData() return self.modData end
    function gun:getCondition() return self.condition end
    function gun:getConditionMax() return 10 end
    function gun:setCondition(value) self.condition = value end
    function gun:getModelIndex() return self.index end
    function gun:setModelIndex(value) self.index = value end
    function gun:getHitChance() return self.hitChance end
    function gun:setHitChance(value) self.hitChance = value end
    function gun:isContainsClip() return self.clip end
    function gun:isRoundChambered() return self.chambered end
    function gun:getCurrentAmmoCount() return self.ammo end
    function gun:setJammed(value) self.jammed = value end
    return gun
end

local player = { class = "IsoPlayer", resets = 0 }
function player:getOnlineID() return 3 end
function player:getPrimaryHandItem() return self.gun end
function player:resetEquippedHandsModels() self.resets = self.resets + 1 end
function getPlayerByOnlineID(id) return id == 3 and player or nil end

ISRackFirearm = { rackBullet = function(self)
    self.gun.chambered = self.gun.ammo > 0
    if self.gun.chambered then self.gun.ammo = self.gun.ammo - 1 end
end }
ISInsertMagazine = { loadAmmo = function(self) self.gun.clip, self.gun.ammo = true, 15 end }
ISEjectMagazine = { unloadAmmo = function(self) self.gun.clip, self.gun.ammo = false, 0 end }

dofile(LUA .. "server/RVFGuns_Server.lua")
dofile(LUA .. "client/RVFGuns_Client.lua")
local Gun = require("RVFGuns/Gun")

local gun = newGun("Base.Pistol")
RVFGuns.onCreate(gun)
check("a new gun gets its picture by what it is, not by chance", gun.index == 2 and not gun:hasModData())
local hammer = newGun("Base.Hammer")
RVFGuns.onCreate(hammer)
check("other items are left alone", hammer.index == 7)

handlers.OnEquipPrimary(player, gun)
local care = Gun.careOf(gun)
check("taking an old gun in hand starts its care and tells its owner", care.dirt == 30 and care.oil == 50 and synced == 1)

local function shoot()
    gun.chambered = gun.ammo > 0
    if gun.chambered then gun.ammo = gun.ammo - 1 end
    handlers.OnWeaponSwingHitPoint(player, gun)
end

ISInsertMagazine.loadAmmo({ character = player, gun = gun })
check("a magazine shows", gun.index == 0)
ISRackFirearm.rackBullet({ character = player, gun = gun })
sent = {}
for _ = 1, 14 do shoot() end
check("firing sends no picture while the look stays the same", #sent == 0 and gun.index == 0)
shoot()
check("the last round leaves the slide open, and everyone is told once",
    gun.index == 1 and #sent == 1 and sent[1].args.index == 1 and sent[1].args.player == 3 and sent[1].args.item == 42)
ISEjectMagazine.unloadAmmo({ character = player, gun = gun })
check("without the magazine the slide stays open", gun.index == 3)
ISInsertMagazine.loadAmmo({ character = player, gun = gun })
check("with a new magazine it is still open", gun.index == 1)
ISRackFirearm.rackBullet({ character = player, gun = gun })
check("racking closes it", gun.index == 0 and gun.chambered)

care.dirt = 49.99
sent = {}
shoot()
check("the round that makes it dirty changes the look for everyone", gun.index == 4 and #sent == 1 and sent[1].args.index == 4)

local seen = { index = 0 }
function seen:getID() return 42 end
function seen:setModelIndex(value) self.index = value end
player.gun = seen
handlers.OnServerCommand("RVFGuns", "look", sent[1].args)
check("the other player's game shows that look", seen.index == 4 and player.resets == 1)
handlers.OnServerCommand("RVFGuns", "look", { player = 9, item = 42, index = 0 })
handlers.OnServerCommand("RVFGuns", "look", { player = 3, item = 41, index = 0 })
check("a message about someone out of sight or another gun does nothing", seen.index == 4)

roll = 0
gun.ammo = 5
shoot()
check("a bad roll jams the gun", gun.jammed)
gun.jammed, SandboxVars.RVFGuns.Jams = false, 1
shoot()
check("with jams off it never does", not gun.jammed)

care.parts, gun.condition = 0.001, 1
shoot()
check("a worn out barrel costs a third of the hit chance", gun.hitChance == 33 and care.hitChanceLost == 17)
gun.hitChance = gun.hitChance + 10
care.parts, gun.condition = 100, 10
Gun.updateHitChance(gun)
check("a new barrel brings it back and an attachment's share stays", gun.hitChance == 60)

onServer = false
player.resets = 0
care.dirt = 0
Gun.updateLook(gun)
care.dirt = 96
RVFGuns.Server.showLook(player, gun)
check("alone, the look changes at once without a message", gun.index >= 8 and player.resets == 1)

print(failed == 0 and "RVF Guns gun: all passed" or ("RVF Guns gun: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
