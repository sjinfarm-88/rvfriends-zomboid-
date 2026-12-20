local G = dofile("tools/lua-tests/game.lua")
local ROOT = "installer/RVFBodyModel/42/media/lua/"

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

local core = io.open("installer/RVFBody/42/media/lua/shared/RVFBody/Core.lua"):read("*a")
local theirs = loadstring("return " .. core:match("B%.HEIGHTS = (%b{})"))()
for id, range in pairs(theirs) do
    local ours = M.HEIGHTS[id]
    G.same(ours and (ours.min .. "/" .. ours.max .. "/" .. ours.default), range.min .. "/" .. range.max .. "/" .. range.default,
        "heights: built-in " .. id .. " range matches RVF Body's")
end

G.finish()
