local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Body/RVFBodyModel/42/media/lua/"

local now, chosen, heights, models, pieces = 5000, {}, {}, {}, {}
ItemBodyLocation = { HAT = { id = "base:hat" }, get = function() return nil end }
CharacterStat = { PANIC = "panic", UNHAPPINESS = "unhappiness", ENDURANCE = "endurance" }
SandboxVars = { RVFBodyModel = { EveryoneAverage = true } }
ModData = { get = function() error("nobody's record can be asked for without RVF Body") end }
function getGameTime() return { getWorldAgeHours = function() return 0 end } end
function getTimestampMs() return now end
function getText(key) return key end
function isServer() return false end
function isClient() return false end
function RVFBodyModel_isKnown() return true end
function RVFBodyModel_choose(name, body)
    local changed = chosen[name] ~= body
    chosen[name] = body
    return changed
end
function RVFBodyModel_modelFor(_, body) return "model of " .. tostring(body) end
function RVFBodyModel_setHeight(name, height) heights[name] = height end

local visual = {
    getHairModel = function() return "" end,
    getSkinTextureIndex = function() return 1 end,
    getModel = function() return models.now end,
    setForceModel = function(_, model) models.now = model end,
    getBodyVisuals = function() return { size = function() return #pieces end, get = function(_, i) return pieces[i + 1] end } end,
    addBodyVisualFromItemType = function(_, id)
        local piece = { getItemType = function() return id end, getAlternateModelName = function(p) return p.text end,
            setAlternateModelName = function(p, text) p.text = text end, getTextureChoice = function(p) return p.choice end,
            setTextureChoice = function(p, n) p.choice = n end }
        pieces[#pieces + 1] = piece
        return piece
    end,
}
local he = {
    getUsername = function() return "he" end, isDead = function() return false end, isFemale = function() return false end,
    getHumanVisual = function() return visual end, getWornItem = function() return nil end, resetModelNextFrame = function() end,
    getWornItems = function() return { size = function() return 0 end } end,
    getStats = function() return { get = function() return 0 end } end,
}
function getNumActivePlayers() return 1 end
function getSpecificPlayer() return he end

RVFBody = nil
for _, file in ipairs({ "shared/RVFBodyModel/Choice", "shared/RVFBodyModel/Heads", "server/RVFBodyModel/Ears", "client/RVFBodyModel/Client",
    "client/RVFBodyModel/Options" }) do
    G.check(pcall(dofile, ROOT .. file .. ".lua"), "alone: " .. file .. " loads without RVF Body")
end
for _, name in ipairs({ "OnMainMenuEnter", "OnGameStart", "OnTick", "EveryOneMinute", "OnReceiveGlobalModData" }) do
    for _, handler in ipairs(G.events[name] or {}) do G.check(pcall(handler, "RVFBody_he"), "alone: " .. name .. " runs") end
end
G.same(chosen.he, "M_Average", "alone: he wears the plain body")
G.same(models.now, "model of M_Average", "alone: and is drawn with it")
G.same(heights.he, 1, "alone: at the usual height")
G.same(#pieces == 1 and pieces[1].text, "M_Average/100", "alone: with his own ears and the note for later")
G.same(RVFBodyModel.wornTone(visual), nil, "alone: and no elven tone")

G.finish()
