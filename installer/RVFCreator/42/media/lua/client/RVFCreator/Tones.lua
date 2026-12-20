require "RVFCreator/Core"

local C = RVFCreator
local Tn = {}
C.Tones = Tn

function Tn.available()
    return RVFBody ~= nil and type(RVFBody.skinTones) == "function"
end

local function heritageId()
    local h = C.Model and C.Model.heritage()
    return h and h.id or "human"
end

function Tn.list()
    if not Tn.available() then return nil end
    local ok, tones = pcall(RVFBody.skinTones, heritageId())
    if ok and type(tones) == "table" and #tones > 0 then return tones end
    return nil
end

local function gameTones()
    local out = {}
    for _, t in ipairs(RVFBody and RVFBody.SKIN_TONES or {}) do
        if t.game then out[t.game] = t.rgb end
    end
    return out
end

function Tn.gameIndex(tone)
    if tone.game then return tone.game end
    local best, bestD = 1, math.huge
    for index, rgb in pairs(gameTones()) do
        local d = 0
        for i = 1, 3 do d = d + (rgb[i] - tone.rgb[i]) ^ 2 end
        if d < bestD then best, bestD = index, d end
    end
    return best
end

function Tn.colour(tone)
    return { r = tone.rgb[1] / 255, g = tone.rgb[2] / 255, b = tone.rgb[3] / 255 }
end

function Tn.label(tone)
    return getTextOrNull(tone.nameKey) or tone.id
end

function Tn.reset()
    Tn.id = nil
end

local function find(tones, id)
    for _, t in ipairs(tones) do
        if t.id == id then return t end
    end
end

function Tn.current()
    local tones = Tn.list()
    if not tones then return nil end
    local picked = Tn.id and find(tones, Tn.id)
    if picked then return picked end
    local index = C.Model.skinIndex()
    for _, t in ipairs(tones) do
        if t.game == index then return t end
    end
    return tones[1]
end

function Tn.set(tone)
    Tn.id = tone.id
    C.Model.setSkin(Tn.gameIndex(tone))
end

function Tn.fit()
    local tone = Tn.current()
    if not tone then return end
    if tone.id ~= Tn.id or Tn.gameIndex(tone) ~= C.Model.skinIndex() then Tn.set(tone) end
end

function Tn.saved()
    local tone = Tn.current()
    return tone and tone.id or nil
end

function Tn.restore(id)
    local tones = Tn.list()
    local tone = tones and id and find(tones, id)
    if tone then Tn.set(tone) end
    return tone ~= nil
end

return Tn
