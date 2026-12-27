local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded = {}
function require(name)
    if not name:find("^RVFGuns/") then return true end
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end
Events = setmetatable({}, { __index = function() return { Add = function() end } end })
SandboxVars = {}
local onServer, sent, roll = false, {}, 0
function isServer() return onServer end
function isClient() return false end
function sendServerCommand(_, _, command, args) table.insert(sent, { command = command, args = args }) end
function ZombRandFloat() return roll end

local MODELS = { size = function() return 6 end }
local function newMagazine(rounds, index)
    local magazine = { rounds = rounds, index = index, modData = {} }
    function magazine:hasModData() for _ in pairs(self.modData) do return true end return false end
    function magazine:getModData() return self.modData end
    function magazine:getFullType() return "Base.9mmClip" end
    function magazine:getID() return 7 end
    function magazine:getMaxAmmo() return 15 end
    function magazine:getStaticModelsByIndex() return MODELS end
    function magazine:getCurrentAmmoCount() return self.rounds end
    function magazine:getModelIndex() return self.index end
    function magazine:setModelIndex(value) self.index = value end
    return magazine
end
local carried = {}
local player = { getOnlineID = function() return 3 end, getInventory = function()
    return { getItems = function()
        return { size = function() return #carried end, get = function(_, i) return carried[i + 1] end }
    end }
end }
local gun = { modData = {}, clip = false }
function gun:getFullType() return "Base.Pistol" end
function gun:hasModData() return true end
function gun:getModData() return self.modData end
function gun:isContainsClip() return self.clip end
function gun:getMagazineType() return "Base.9mmClip" end

ISInsertMagazine = { start = function() end }
ISEjectMagazine = { complete = function() return true end }
ISLoadBulletsInMagazine, ISUnloadBulletsFromMagazine = { complete = function() return true end }, {}
local MagazineLook = require("RVFGuns/MagazineLook")
dofile(LUA .. "server/RVFGuns_MagazineLooks.lua")

local magazine = newMagazine(0, 4)
RVFGuns.onCreateMagazine(magazine)
check("a new magazine is as issued and empty", magazine.index == 3)
magazine.rounds = 15
check("the action still says it is done", ISLoadBulletsInMagazine.complete({ character = player, magazine = magazine }) == true)
check("with rounds it shows them", magazine.index == 0)

local wear = { A = 35, B = 50, C = 15 }
local function found(value)
    roll, magazine.modData = value, {}
    MagazineLook.startFound(magazine, wear)
    return magazine.index
end
check("a found one is worn by place", found(34) == 0 and found(84) == 1 and found(86) == 2)

local function insert(from)
    gun.clip = true
    ISInsertMagazine.start({ character = player, gun = gun, magazine = from })
end
local function eject(rounds)
    carried, gun.clip = { newMagazine(15, 0), newMagazine(rounds, 3) }, false
    ISEjectMagazine.complete({ character = player, gun = gun })
    return carried[2].index
end
insert(magazine)
check("a neglected one comes out neglected, and empty", eject(0) == 5)
check("the others stay as they are", carried[1].index == 0)
insert(magazine)
MagazineLook.clean(gun)
check("cleaning the gun helps its magazine", eject(3) == 1)
insert(newMagazine(15, 0))
MagazineLook.clean(gun)
check("and doesn't harm a good one", eject(3) == 0)
gun.modData.RVFGuns = { dirt = 99, rust = 80, parts = 20, oil = 0 }
check("one found in a gun looks like the gun", eject(3) == 2)

insert(newMagazine(15, 0))
eject(15)
local mine = carried[2]
local before = mine.index
roll = 99
MagazineLook.startFound(mine, wear)
check("a magazine a player has used keeps its look when a locker fills again", mine.index == before and before ~= 2)
local gunItem = { getMaxAmmo = function() return 15 end, getStaticModelsByIndex = function() return nil end }
check("other things are left alone", not MagazineLook.isOurs(gunItem))
onServer = true
ISLoadBulletsInMagazine.complete({ character = player, magazine = newMagazine(5, 3) })
check("on a server the owner is told", #sent == 1 and sent[1].command == "magazine" and sent[1].args.index == 0)

print(failed == 0 and "RVF Guns magazine looks: all passed" or ("RVF Guns magazine looks: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
