require "RVFCreator/Core"

local C = RVFCreator
local Ht = {}
C.Height = Ht

Ht.RANGES = {
    human = { 95, 105, 100 }, halfelf = { 97, 107, 102 }, highelf = { 103, 110, 106 },
    woodelf = { 94, 101, 97 }, darkelf = { 98, 105, 101 },
}

local function heritageId()
    local h = C.Model and C.Model.heritage()
    return h and h.id or "human"
end

function Ht.available()
    return C.Body.available() and (type(RVFBodyModel_previewHeightUI) == "function" or type(RVFBodyModel_setHeight) == "function"
        or (RVFBodyModel ~= nil and RVFBodyModel.HEIGHTS ~= nil))
end

function Ht.range()
    local id = heritageId()
    if RVFBodyModel and type(RVFBodyModel.heightRange) == "function" then
        local ok, lo, hi, def = pcall(RVFBodyModel.heightRange, id)
        if ok and type(lo) == "table" then lo, hi, def = lo.min or lo[1], lo.max or lo[2], lo.default or lo[3] end
        if ok and tonumber(lo) and tonumber(hi) then return tonumber(lo), tonumber(hi), tonumber(def) or tonumber(lo) end
    end
    local r = Ht.RANGES[id] or Ht.RANGES.human
    return r[1], r[2], r[3]
end

function Ht.reset()
    Ht.picked = nil
end

function Ht.current()
    local lo, hi, def = Ht.range()
    if not Ht.picked then return def end
    return math.max(lo, math.min(hi, Ht.picked))
end

function Ht.set(percent)
    Ht.picked = percent
end

function Ht.saved()
    if not Ht.available() then return nil end
    return tostring(Ht.current())
end

function Ht.choice()
    return Ht.available() and Ht.picked and tostring(Ht.current()) or ""
end

function Ht.restore(text)
    local v = tonumber(text)
    Ht.picked = v and v == math.floor(v) and v or nil
end

function Ht.preview(avatar, percent)
    if type(RVFBodyModel_previewHeightUI) ~= "function" or not avatar or not avatar.javaObject then return end
    pcall(RVFBodyModel_previewHeightUI, avatar.javaObject, (percent or Ht.current()) / 100)
end

function Ht.clear(avatar)
    if type(RVFBodyModel_previewHeightUI) ~= "function" or not avatar or not avatar.javaObject then return end
    pcall(RVFBodyModel_previewHeightUI, avatar.javaObject, 1.0)
end

return Ht
