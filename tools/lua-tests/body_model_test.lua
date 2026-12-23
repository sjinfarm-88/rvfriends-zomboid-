local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Body/RVFBodyModel/42/media/lua/"

local HOOD = { id = "rvfbody:cloakhood" }
local registered = { ["rvfbody:cloakhood"] = HOOD }
ItemBodyLocation = { HAT = { id = "base:hat" }, get = function(id) return registered[id] end }
CharacterStat = { PANIC = "panic", UNHAPPINESS = "unhappiness", ENDURANCE = "endurance" }
function getGameTime() return { getWorldAgeHours = function() return 0 end } end

local function player(name, worn)
    local stats = { panic = 0, unhappiness = 0, endurance = 1 }
    return {
        getUsername = function() return name end,
        getWornItem = function(_, loc) return worn[loc] end,
        getStats = function() return { get = function(_, stat) return stats[stat] end } end,
    }
end

dofile(ROOT .. "shared/RVFBodyModel/Choice.lua")
dofile(ROOT .. "server/RVFBodyModel/Ears.lua")
local M = RVFBodyModel
local worn = {}
G.same(M.earPoseFor(player("bare", worn)), "Neutral", "ears: a bare head follows the mood")
worn[HOOD] = { "hood" }
G.same(M.earPoseFor(player("hooded", worn)), "Tucked", "ears: RVF Body's raised elven hood tucks them")
worn[HOOD] = nil
worn[ItemBodyLocation.HAT] = { "hat" }
G.same(M.earPoseFor(player("hatted", worn)), "Tucked", "ears: a hat still tucks them")

registered = {}
dofile(ROOT .. "server/RVFBodyModel/Ears.lua")
G.same(M.earPoseFor(player("noBody", { [HOOD] = { "hood" } })), "Neutral", "ears: without RVF Body's hood slot nothing breaks")

dofile(ROOT .. "client/RVFBodyModel/Client.lua")
RVFBody = nil
G.same(M.heightRange("highelf").max, 110, "heights: without RVF Body the built-in ranges are used")
RVFBody = { heightRange = function() return { min = 90, max = 99, default = 95 } end }
G.same(M.heightRange("highelf").max, 99, "heights: RVF Body's ranges win when it answers")
RVFBody = { heightRange = function() return nil end }
G.same(M.heightRange("woodelf").max, 101, "heights: no answer from RVF Body falls back")

local records = {}
RVFBody = { key = function(name) return name end, heritages = { highelf = { elven = true } },
    Client = { lookOf = function(p) return records[p:getUsername()].look end, get = function(p) return records[p:getUsername()] end } }
ModData = { get = function(key) return records[key] end }
function RVFBodyModel_isKnown(id) return id == "M_Heavy" end
local function elf(name, look)
    records[name] = { heritage = "highelf", look = look }
    return { getUsername = function() return name end, isFemale = function() return false end }
end
local onHeavy, onGame, noPick, oldPick = elf("a", { body = "M_Heavy" }), elf("b", { body = "game" }), elf("c", nil), elf("d", { body = "M_Gone" })
SandboxVars = { RVFBodyModel = { EveryoneAverage = false } }
G.same(M.bodyFor(onHeavy), "M_Heavy", "body: the picked build is worn")
G.same(M.earSetFor(onHeavy), "HighElf", "ears: an elf on our body gets elf ears")
G.same(M.bodyFor(onGame), nil, "body: picking the game's body keeps it")
G.same(M.earSetFor(onGame), nil, "ears: none on the game's body, they are made for our head")
G.same(M.bodyFor(noPick), nil, "body: no pick and the sandbox option off keeps the game's body")
G.same(M.earSetFor(noPick), nil, "ears: none without our body")
G.same(M.bodyFor(oldPick), "M_ElfSlender", "body: a build we no longer have falls back to the elf build")
SandboxVars.RVFBodyModel.EveryoneAverage = true
G.same(M.bodyFor(noPick), "M_ElfSlender", "body: the sandbox option gives elves the elf build")
G.same(M.earSetFor(noPick), "HighElf", "ears: and their ears")
G.same(M.bodyFor(onGame), nil, "body: the game's body stays picked with the sandbox option on")

local core = io.open("mods/Body/RVFBody/42/media/lua/shared/RVFBody/Core.lua"):read("*a")
local theirs = loadstring("return " .. core:match("B%.HEIGHTS = (%b{})"))()
for id, range in pairs(theirs) do
    local ours = M.HEIGHTS[id]
    G.same(ours and (ours.min .. "/" .. ours.max .. "/" .. ours.default), range.min .. "/" .. range.max .. "/" .. range.default,
        "heights: built-in " .. id .. " range matches RVF Body's")
end

G.finish()
