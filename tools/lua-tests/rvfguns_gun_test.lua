local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded = {}
function require(name)
    if name:find("^TimedActions/") or name == "RVFGuns_Server" then return true end
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end

local handlers = {}
Events = setmetatable({}, { __index = function(_, event)
    return { Add = function(handler)
        local first = handlers[event]
        handlers[event] = first and function(...) first(...) handler(...) end or handler
    end, Remove = function() handlers[event] = nil end }
end })

local onServer, roll, sent, synced = true, 1, {}, 0
function isClient() return false end
function isServer() return onServer end
function instanceof(object, class) return object.class == class end
function ZombRandFloat() return roll end
function getText(key) return key end
HaloTextHelper = { addBadText = function(_, text) told = text end }
function sendServerCommand(first, ...)
    if first == player then
        local _, command, args = ...
        handlers.OnServerCommand("RVFGuns", command, args)
        return
    end
    local module, command, args = first, ...
    sent[#sent + 1] = { module = module, command = command, args = args }
end
function syncItemFields() synced = synced + 1 end
function syncHandWeaponFields() end
SandboxVars = { RVFGuns = { Jams = 2 } }

local function newGun(fullType)
    local gun = { modData = {}, condition = 10, index = 7, hitChance = 50, ammo = 0, clip = false, chambered = false, jammed = false }
    function gun:getFullType() return fullType end
    function gun:getID() return 42 end
    function gun:getContainer() return nil end
    function gun:getWorldItem() return nil end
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
    function gun:getWeaponPart(place) return place == "Scope" and self.scope end
    function gun:isRoundChambered() return self.chambered end
    function gun:getCurrentAmmoCount() return self.ammo end
    function gun:setCurrentAmmoCount(rounds) self.ammo = rounds end
    function gun:getMaxAmmo() return 1 end
    function gun:getUser() return player and player.gun == self and player or nil end
    function gun:isJammed() return self.jammed end
    function gun:haveChamber() return not fullType:find("Revolver") end
    function gun:getSpentRoundCount() return self.spent or 0 end
    function gun:getFireMode() return self.fireMode end
    function gun:getAmmoType() return { getItemKey = function() return "Base.Bullets9mm" end } end
    function gun:getWeaponSpritesByIndex()
        local names = {}
        for i = 0, 11 do names[i + 1] = fullType .. " " .. i end
        return { size = function() return #names end, get = function(_, i) return names[i + 1] end }
    end
    function gun:setJammed(value) self.jammed = value end
    return gun
end

player = { class = "IsoPlayer", resets = 0 }
function player:getOnlineID() return 3 end
function player:getInventory() return { getItemById = function() return nil end } end
function player:getPrimaryHandItem() return self.gun end
function player:resetEquippedHandsModels() self.resets = self.resets + 1 end
function player:getCurrentSquare() return self.square end
function player:getVehicle() return nil end
function player:isLocalPlayer() return true end
function player:isAttackButtonDown() return self.trigger end
function player:setBannedAttacking(value) self.banned = value end
function getPlayer() return player end
function getPlayerByOnlineID(id) return id == 3 and player or nil end

ISTransferAction = { GetDropItemOffset = function() return 0.5, 0.5, 0 end }
function instanceItem(key) return key end
ISRackFirearm = { removeBullet = function(self) self.gun.toPocket = true end, rackBullet = function(self)
    if self.gun.chambered then ISRackFirearm.removeBullet(self) end
    self.gun.chambered = self.gun.ammo > 0
    if self.gun.chambered then self.gun.ammo = self.gun.ammo - 1 end
end }
ISInsertMagazine = { loadAmmo = function(self) self.gun.clip, self.gun.ammo = true, 15 end, complete = function() return true end }
ISReloadWeaponAction = {
    serverStart = function(self) self.gun.spent = 0 end,
    loadAmmo = function(self) self.gun.ammo = self.gun.ammo + 1 end,
    complete = function() return true end,
}
ISUnloadBulletsFromFirearm = { serverStart = function() end, complete = function() return true end }
ISUpgradeWeapon = { complete = function(self) self.weapon.scope = true return true end }
ISRemoveWeaponUpgrade = { complete = function(self) self.weapon.scope = nil return true end }
ISEjectMagazine = { unloadAmmo = function(self) self.gun.clip, self.gun.ammo = false, 0 end, complete = function() return true end }

Perks, skill = { Maintenance = "Maintenance" }, 0
function player:getPerkLevel() return skill end
function player:isDead() return false end
function player:isOutside() return self.outside end
clock, rains, world = 100, false, {}
ModData = { getOrCreate = function() return world end }
function getGameTime() return { getWorldAgeHours = function() return clock end } end
function getClimateManager() return { isRaining = function() return rains end } end
local function javaList(items)
    return { size = function() return #items end, get = function(_, i) return items[i + 1] end }
end
function getOnlinePlayers() return javaList({ player }) end

RecipeCodeOnCreate = { shotgunSawnoff = function(recipe) recipe.done = true end }

dofile(LUA .. "server/RVFGuns_Server.lua")
dofile(LUA .. "server/RVFGuns_Time.lua")
local animEvents = 0
for _, action in ipairs({ ISReloadWeaponAction, ISRackFirearm, ISUnloadBulletsFromFirearm }) do
    action.animEvent = function() animEvents = animEvents + 1 end
end
dofile(LUA .. "client/RVFGuns_Client.lua")
local pictures = {}
function getScriptManager()
    return { getModelScript = function(_, name)
        return { getMeshName = function() return "mesh " .. name end, getTextureName = function() return "texture " .. name end }
    end }
end
function loadStaticZomboidModel(name) pictures[#pictures + 1] = name end
dofile(LUA .. "client/RVFGuns_LoadAhead.lua")
local fired = handlers.OnWeaponSwingHitPoint
local Gun = require("RVFGuns/Gun")

local function moveMagazine(action, move, self)
    action[move](self)
    action.complete(self)
end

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
    fired(player, gun)
end

moveMagazine(ISInsertMagazine, "loadAmmo", { character = player, gun = gun })
check("a magazine shows", gun.index == 0)
ISRackFirearm.rackBullet({ character = player, gun = gun })
sent = {}
for _ = 1, 14 do shoot() end
check("firing sends no picture while the look stays the same", #sent == 0 and gun.index == 0)
shoot()
check("the last round leaves the slide open, and everyone is told once",
    gun.index == 1 and #sent == 1 and sent[1].args.index == 1 and sent[1].args.player == 3 and sent[1].args.item == 42)
moveMagazine(ISEjectMagazine, "unloadAmmo", { character = player, gun = gun })
check("without the magazine the slide stays open", gun.index == 3)
moveMagazine(ISInsertMagazine, "loadAmmo", { character = player, gun = gun })
check("with a new magazine it is still open", gun.index == 1)
ISRackFirearm.rackBullet({ character = player, gun = gun })
check("racking closes it", gun.index == 0 and gun.chambered)

care.dirt = 49.99
sent = {}
shoot()
check("the round that makes it dirty changes the look for everyone", gun.index == 4 and #sent == 1 and sent[1].args.index == 4)

local seen = { index = 0 }
function seen:getID() return 42 end
function seen:getFullType() return "Base.Pistol" end
function seen:getModelIndex() return self.index end
function seen:getWeaponSpritesByIndex() return nil end
function seen:setModelIndex(value) self.index = value end
player.gun = seen
handlers.OnServerCommand("RVFGuns", "look", sent[1].args)
check("the other player's game shows that look", seen.index == 4 and player.resets == 1)
handlers.OnServerCommand("RVFGuns", "look", { player = 9, item = 42, index = 0 })
handlers.OnServerCommand("RVFGuns", "look", { player = 3, item = 41, index = 0 })
check("a message about someone out of sight or another gun does nothing", seen.index == 4)
local second, theirs = { getInventory = function(self) return self.pocket end }, {}
function theirs:setModelIndex(value) self.index = value end
second.pocket = { getItemById = function(_, id) return id == 77 and theirs or nil end }
local first = getPlayerByOnlineID
function getPlayerByOnlineID(id) return id == 4 and second or first(id) end
handlers.OnServerCommand("RVFGuns", "magazine", { player = 4, item = 77, index = 3 })
check("the second player on a screen sees their own magazine change", theirs.index == 3)
local toldWho
local showJam = RVFGuns.showJam
RVFGuns.showJam = function(who) toldWho = who end
handlers.OnServerCommand("RVFGuns", "jam", { player = 4, kind = "feed" })
RVFGuns.showJam = showJam
check("and reads of their own jam", toldWho == second)

roll = 0
gun.ammo = 5
shoot()
check("a bad roll jams the gun", gun.jammed)
local rack = { character = player, gun = gun }
setmetatable(rack, { __index = ISRackFirearm })
care.jam, gun.ammo, gun.chambered = "double", 5, true
rack:rackBullet()
check("a double feed holds while the magazine is in", gun.jammed and told == "IGUI_RVFGuns_Jam_double")
gun.clip = false
local onGround
player.square = { AddWorldInventoryItem = function(_, item) onGround = item end }
rack:rackBullet()
check("with the magazine out one rack clears it", not gun.jammed and care.jam == nil)
check("the live round falls on the ground and not in a pocket", onGround == "Base.Bullets9mm" and not gun.toPocket)
gun.clip, gun.jammed, care.jam = true, true, "eject"
rack:rackBullet()
local afterOne = gun.jammed
rack:rackBullet()
check("a stuck case takes two racks", afterOne and not gun.jammed)
gun.ammo = 5
gun.jammed, SandboxVars.RVFGuns.Jams = false, 1
shoot()
check("with jams off it never does", not gun.jammed)

local snub = newGun("Base.Revolver_Short")
RVFGuns.onCreate(snub)
check("an empty revolver shows an empty cylinder", snub.index == 2)
local load = { character = player, gun = snub }
ISReloadWeaponAction.serverStart(load)
check("loading swings the cylinder out", snub.index == 3)
ISReloadWeaponAction.loadAmmo(load)
check("and shows the first round in it", snub.index == 1)
check("done, it closes, and the action still says it worked", ISReloadWeaponAction.complete(load) == true and snub.index == 0)
SandboxVars.RVFGuns.Jams = 1
snub.ammo, snub.spent = 0, 1
fired(player, snub)
check("fired cases stay in the cylinder", snub.index == 0)
ISUnloadBulletsFromFirearm.serverStart(load)
ISUnloadBulletsFromFirearm.serverStop(load)
check("a broken off unloading closes it too", snub.index == 0)
SandboxVars.RVFGuns.Jams, roll, snub.ammo = 2, 0, 3
fired(player, snub)
check("a dirty revolver can bind, and says so", snub.jammed and told == "IGUI_RVFGuns_Jam_bind")
local bound = setmetatable({ character = player, gun = snub }, { __index = ISRackFirearm })
bound:rackBullet()
check("freeing the cylinder costs no round", not snub.jammed and snub.ammo == 3 and not snub.toPocket)
load.gun.ammo, load.gun.toPocket = 1, false
onGround = nil
ISRackFirearm.removeBullet(load)
check("rounds taken out of a revolver go in the pocket", snub.toPocket and onGround == nil)

local pump = newGun("Base.Shotgun")
RVFGuns.onCreate(pump)
pump.ammo = 4
handlers.OnEquipPrimary(player, pump)
fired(player, pump)
check("an empty chamber can't jam: the next shell comes with the pump", not pump.jammed and pump.index % 2 == 0)
local pumping = setmetatable({ character = player, gun = pump }, { __index = ISRackFirearm })
SandboxVars.RVFGuns.Jams = 1
pumping:rackBullet()
check("the pump goes back and brings a shell", pump.chambered and not pump.jammed and pump.index % 2 == 1)
ISRackFirearm.complete(pumping)
check("and forward again at the end", pump.index % 2 == 0)
SandboxVars.RVFGuns.Jams, roll, pump.chambered = 2, 0, false
pumping:rackBullet()
check("a dirty one can jam on the way", pump.jammed and Gun.careOf(pump).jam ~= "double")
ISRackFirearm.complete(pumping)

local Catalog = require("RVFGuns/Catalog")
Catalog.guns["Base.TestBolt"] = { kind = "manualrifle", action = "bolt", life = 15000, jamBase = 0 }
local bolt = newGun("Base.TestBolt")
local loadBolt = setmetatable({ character = player, gun = bolt }, { __index = ISReloadWeaponAction })
loadBolt:serverStart()
check("a bolt rifle is loaded with the bolt open", bolt.index % 2 == 1)
loadBolt:complete()
check("and closed at the end", bolt.index % 2 == 0)

local garand, thrown = newGun("RVFGuns.M1GAR"), nil
function garand:getMagazineType() return "RVFGuns.Mag_ENBLOC_8" end
function garand:setContainsClip(value) self.clip = value end
local clip = { index = 0 }
function clip:getMaxAmmo() return 8 end
function clip:getStaticModelsByIndex() return javaList({ 1, 2, 3, 4, 5, 6 }) end
function clip:getCurrentAmmoCount() return 0 end
function clip:getModelIndex() return self.index end
function clip:setModelIndex(index) self.index = index end
local instanceItemBefore = instanceItem
function instanceItem(key) clip.key = key return clip end
local squareBefore = player.square
player.square = { AddWorldInventoryItem = function(_, item) thrown = item end }
garand.clip, garand.ammo, garand.chambered = true, 1, true
fired(player, garand)
check("the Garand keeps its clip while rounds are left", garand.clip and not thrown)
garand.ammo, garand.chambered = 0, false
fired(player, garand)
check("and throws it out with the last case, bolt open", not garand.clip and thrown.key == "RVFGuns.Mag_ENBLOC_8" and thrown.index >= 3 and garand.index % 2 == 1)
player.square, instanceItem = squareBefore, instanceItemBefore

local thompson = newGun("RVFGuns.M1A1T")
thompson.clip, thompson.ammo, thompson.chambered = true, 2, true
fired(player, thompson)
check("an open bolt gun is ready with its bolt back", thompson.index % 4 == 1)
thompson.clip = false
Gun.updateLook(thompson)
check("and stays cocked without its magazine", thompson.index % 4 == 3)
thompson.clip, thompson.ammo, thompson.chambered = true, 0, false
fired(player, thompson)
check("the bolt closes on the last round", thompson.index % 4 == 0)
thompson.clip = false
Gun.updateLook(thompson)
check("and stays forward with the magazine out", thompson.index % 4 == 2)

local old788 = newGun("Base.HuntingRifle")
old788.ammo = 4
function old788:getMaxAmmo() return 3 end
function old788:setContainsClip(value) self.clip = value end
function old788:setCurrentAmmoCount(value) self.ammo = value end
Gun.startCare(old788)
check("a loaded Remington from before the mod gets a magazine", old788.clip and old788.ammo == 3)
local empty788 = newGun("Base.HuntingRifle")
Gun.startCare(empty788)
check("an empty one doesn't", not empty788.clip)

local mp5 = newGun("RVFGuns.MP5A3")
mp5.clip, mp5.ammo, mp5.chambered = true, 0, false
fired(player, mp5)
check("an MP5 doesn't stay open when empty", mp5.index % 4 == 0)

local sxs = newGun("Base.DoubleBarrelShotgun")
function sxs:haveChamber() return false end
sxs.ammo, sxs.index = 1, 0
Gun.startCare(sxs).dirt = 100
roll = 0
fired(player, sxs)
check("a double barrel has no action that could jam", not sxs.jammed)
local loadSxs = setmetatable({ character = player, gun = sxs }, { __index = ISReloadWeaponAction })
loadSxs:serverStart()
check("it breaks open to be loaded", sxs.index % 2 == 1)
loadSxs:complete()
check("and closes at the end", sxs.index % 2 == 0)

local tube = newGun("RVFGuns.M60R")
Gun.startCare(tube).dirt = 0
roll, tube.chambered = 1, false
fired(player, tube)
check("a tube-fed .22 stays open after its last round", tube.index % 2 == 1)
tube.chambered = true
fired(player, tube)
check("and not before", tube.index % 2 == 0)

local sks = newGun("RVFGuns.SKS")
sks.ammo = 0
local loadSks = setmetatable({ character = player, gun = sks }, { __index = ISReloadWeaponAction })
loadSks:serverStart()
check("an SKS is filled from above with its bolt open", sks.index % 2 == 1)
loadSks:complete()
check("which stays open while there is no round in it", sks.index % 2 == 1)
sks.ammo = 9
loadSks:complete()
check("and closes over a round", sks.index % 2 == 0)

local plinker = newGun("RVFGuns.R1022")
Gun.startCare(plinker).dirt = 0
plinker.clip = true
fired(player, plinker)
check("a Ruger 10/22 closes on its last round", plinker.index % 2 == 0)

animEvents = 0
ISRackFirearm.animEvent({ gun = pump }, "changeWeaponSprite", "original")
check("the game's models are not swapped in for ours", animEvents == 0)
ISRackFirearm.animEvent({ gun = pump }, "rackBullet")
ISRackFirearm.animEvent({ gun = newGun("Base.OtherGun") }, "changeWeaponSprite", "original")
check("all else goes on as before", animEvents == 2)

local sawn = newGun("Base.ShotgunSawnoff")
Gun.careOf(pump).dirt, Gun.careOf(pump).parts = 60, 40
local recipe = { getFirstCreatedItem = function() return sawn end, getAllConsumedItems = function() return javaList({ hammer, pump }) end }
RecipeCodeOnCreate.shotgunSawnoff(recipe, player)
check("a sawn-off keeps the old gun's dirt and wear", recipe.done and Gun.careOf(sawn).dirt == 60 and sawn.condition == 4 and sawn.index == 6)
check("but not its jam, and the two are separate guns", Gun.careOf(sawn).jam == nil and Gun.careOf(sawn) ~= Gun.careOf(pump))
local double = newGun("Other.SawnOff")
recipe.getFirstCreatedItem = function() return double end
RecipeCodeOnCreate.shotgunSawnoff(recipe, player)
check("other sawn-offs are left alone", not double:hasModData())

SandboxVars.RVFGuns.Jams = 1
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

dofile(LUA .. "client/RVFGuns_Burst.lua")
local count = handlers.OnWeaponSwingHitPoint
local rifle = newGun("Base.AssaultRifle")
rifle.fireMode, player.trigger = "Auto", true
local bannedAfter = {}
for round = 1, 3 do
    count(player, rifle)
    handlers.OnTick()
    bannedAfter[round] = player.banned or false
end
check("the M16A2 stops after its third round", not bannedAfter[1] and not bannedAfter[2] and bannedAfter[3])
player.trigger = false
handlers.OnTick()
check("letting go of the trigger allows the next burst, and nothing keeps running", player.banned == false and handlers.OnTick == nil)
rifle.fireMode, player.trigger = "Single", true
count(player, rifle)
gun.fireMode = nil
count(player, gun)
check("single shots and the M9 are not counted", handlers.OnTick == nil)

local function shooter()
    local who = { class = "IsoPlayer", trigger = true, shots = 0 }
    function who:isLocalPlayer() return true end
    function who:getPerkLevel() return 0 end
    function who:getOnlineID() return 9 end
    function who:isAttackButtonDown() return self.trigger end
    function who:setBannedAttacking(value) self.banned = value end
    return who
end
local left, right = shooter(), shooter()
rifle.fireMode = "Auto"
for _ = 1, 10 do
    for _, who in ipairs({ left, right }) do
        if not who.banned then
            who.shots = who.shots + 1
            count(who, rifle)
        end
    end
    if handlers.OnTick then handlers.OnTick() end
end
check("two on one screen get three rounds each", left.shots == 3 and right.shots == 3)
left.trigger = false
handlers.OnTick()
check("and each lets go for themselves", left.banned == false and right.banned == true)
right.trigger = false
handlers.OnTick()
check("until nothing keeps running", right.banned == false and handlers.OnTick == nil)

onServer = true
local pocket, bag, shelf, trunk = {}, {}, {}, {}
for _, box in ipairs({ pocket, bag, shelf, trunk }) do
    box.items = {}
    function box:getOutermostContainer() return self == bag and pocket or self end
    function box:getParent() return self == pocket and player or {} end
    function box:getVehiclePart() return self == trunk and {} or nil end
    function box:getWorldItem() return nil end
    function box:getSquare() return { isOutside = function() return true end } end
end
function pocket:getAllEvalRecurse(wanted)
    local found = {}
    for _, item in ipairs(self.items) do if wanted(item) then found[#found + 1] = item end end
    return javaList(found)
end
function player:getInventory() return pocket end
local function gunIn(box)
    local new = newGun("Base.Pistol")
    new.box = box
    function new:getContainer() return self.box end
    function new:getWorldItem() return self.lying end
    if box == pocket or box == bag then pocket.items = { new } end
    return new
end
local function hours(count)
    for _ = 1, count * 6 do
        clock = clock + 1 / 6
        handlers.EveryTenMinutes()
    end
end
local function near(value, wanted) return math.abs(value - wanted) < 0.6 end

local wet = gunIn(pocket)
handlers.EveryTenMinutes()
local wetCare = Gun.careOf(wet)
wetCare.oil, player.outside, rains = 100, true, true
hours(24)
check("a day of rain in the open takes a third of the oil", near(wetCare.oil, 65) and wetCare.rust == 0)
wetCare.oil = 0
hours(24)
check("dry, a day of rain is a quarter of the way to rusted through", near(wetCare.rust, 25))
wetCare.rust, wet.box = 0, bag
handlers.EveryTenMinutes()
wetCare.rust = 0
hours(24)
check("a bag keeps most of the rain off", near(wetCare.rust, 6.25))
wetCare.rust, player.outside = 0, false
hours(24)
check("under a roof the rain does nothing", wetCare.rust < 0.6)

wet.box = pocket
wetCare.dirt = 0
Gun.updateLook(wet)
sent, wetCare.dirt = {}, 60
handlers.EveryTenMinutes()
check("a gun that changes while it is carried shows it to its owner too", #sent == 1 and sent[1].command == "look" and sent[1].args.index == wet.index)
wetCare.dirt = 0
handlers.EveryTenMinutes()

local function putAway(box, lying)
    wet.box, wet.lying, pocket.items = box, lying, {}
    handlers.EveryTenMinutes()
    wetCare.rust, wetCare.oil = 0, 0
    hours(240)
    wet.box, wet.lying, pocket.items = pocket, nil, { wet }
    handlers.OnEquipPrimary(player, wet)
    return wetCare.rust
end
rains = false
check("ten dry days on a shelf", near(putAway(shelf), 25 / 9))
check("in a car it rusts twice as fast", near(putAway(trunk), 50 / 9))
local lawn = { getSquare = function() return { isOutside = function() return true end } end }
check("on open ground eight times", near(putAway(nil, lawn), 200 / 9))
rains = true
check("and rain falls on it while it lies there", putAway(nil, lawn) > 99 and wet.index >= 8)

SuburbsDistributions = { gunstore = { displaycase = { procList = { { name = "GunStorePistols" } } } } }
local Places = require("RVFGuns/Places")
check("a gun shop is told by its shelves", Places.of("gunstore", "displaycase", SuburbsDistributions) == "store")
check("a police car, a soldier's body and an unknown room by name",
    Places.of("PickUpVanLightsPolice", "GloveBox", SuburbsDistributions) == "police"
    and Places.of("Zombie", "ArmyCamoGreen", SuburbsDistributions) == "army"
    and Places.of("kitchen", "counter", SuburbsDistributions) == "home")

local found = newGun("Base.Pistol")
local crate = { class = "ItemContainer", getItems = function() return javaList({ found }) end }
function ZombRandFloat(low, high) return low + (high - low) * 0.95 end
handlers.OnFillContainer("bedroom", "wardrobe", crate)
check("a found gun can be neglected, and shows it", found.index >= 8 and found.condition < 7 and Gun.careOf(found).rust >= 50)
local before = Gun.careOf(found)
handlers.OnFillContainer("bedroom", "wardrobe", crate)
check("a gun that has a past keeps it", Gun.careOf(found) == before)
handlers.OnFillContainer("Container", "Bag_Police", {})
check("a loot table passed as a bag does no harm", true)

local fromZombie = newGun("RVFGuns.SINGLE")
fromZombie.ammo = -1
crate.getItems = function() return javaList({ fromZombie }) end
handlers.OnFillContainer("Zombie", "Hunter", crate)
check("a single shot from a zombie never holds less than nothing", fromZombie.ammo == 1)

local fresh = newGun("Base.Pistol2")
fresh.index, pictures = 2, {}
RVFGuns.loadAhead(fresh)
check("a gun's look and the next one are loaded ahead", #pictures == 8 and pictures[1] == "Base.Pistol2 0" and pictures[8] == "Base.Pistol2 7")
RVFGuns.loadAhead(fresh)
check("and only once", #pictures == 8)
fresh.index = 4
RVFGuns.loadAhead(fresh)
check("the last look follows when the second one shows", #pictures == 12 and pictures[12] == "Base.Pistol2 11")

local topper = newGun("RVFGuns.SINGLE")
topper.ammo = 1
Gun.updateLook(topper)
local cocked = topper.index
topper.ammo = 0
Gun.updateLook(topper)
check("the Topper's hammer is cocked over a shell and down without one", cocked == 0 and topper.index == 2)

local Care = require("RVFGuns/Care")
local topperInfo = require("RVFGuns/Catalog").guns["RVFGuns.SINGLE"]
topperInfo.foldsSights = true
local fitted = ISUpgradeWeapon.complete({ character = player, weapon = topper })
check("folding sights go down under a scope, and the look stays", fitted and topper.index == 14 and Care.lookOfModelIndex(14) == 0)
ISRemoveWeaponUpgrade.complete({ character = player, weapon = topper })
check("and up again without it", topper.index == 2)
topperInfo.foldsSights = nil

local law = newGun("RVFGuns.M72")
RVFGuns.onCreate(law)
check("a LAW is made loaded and folded up", law.ammo == 1 and law.index == 2)
player.gun = law
handlers.OnEquipPrimary(player, law)
check("it is pulled out in the hands", law.index == 0)
law.ammo = 0
handlers.OnWeaponSwingHitPoint(player, law)
check("after its shot it is an empty tube", law.index % 4 == 1)
player.gun = nil
handlers.OnEquipPrimary(player, nil)
check("which doesn't fold up again", law.index % 4 == 3)
law.ammo, player.gun = 1, law
handlers.OnEquipPrimary(player, law)
player.gun = nil
handlers.OnEquipPrimary(player, nil)
check("a loaded one does when it is put away", law.index % 4 == 2)

ProceduralDistributions = { list = { GunStoreAccessories = { items = {} } } }
function require() return {} end
dofile(LUA .. "server/RVFGuns_Loot.lua")
check("cleaning items are added where the list exists", #ProceduralDistributions.list.GunStoreAccessories.items == 8)

print(failed == 0 and "RVF Guns gun: all passed" or ("RVF Guns gun: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
