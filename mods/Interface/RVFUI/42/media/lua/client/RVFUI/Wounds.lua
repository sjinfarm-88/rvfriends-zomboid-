require "RVFUI/Core"

local UI = RVFUI
if UI.Wounds then return end

local Wounds = {}
UI.Wounds = Wounds

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or 0
end

local function yes(f)
    local ok, v = pcall(f)
    return ok and v == true
end

function Wounds.doctorLevel(player)
    return num(function() return player:getPerkLevel(Perks.Doctor) end)
end

function Wounds.infectedShown(bp, doctor)
    if not yes(function() return bp:isInfectedWound() end) or yes(function() return bp:bandaged() end) then return false end
    return doctor > 8 or num(function() return bp:getWoundInfectionLevel() end) * 10 >= 2.5 - doctor
end

-- A bandage clears the game's marks for what is under it until it comes off again. The healing times stay
function Wounds.has(bp, mark, time)
    if yes(function() return bp[mark](bp) end) then return true end
    return yes(function() return bp:bandaged() end) and num(function() return bp[time](bp) end) > 0
end

-- setStitched ends the bleeding and the deep wound, and HasInjury leaves stitches out, so ask for them by name
local STITCHES_HOLD = 40
function Wounds.stitches(bp)
    if not Wounds.has(bp, "stitched", "getStitchTime") then return nil end
    return num(function() return bp:getStitchTime() end) > STITCHES_HOLD and "closed" or "fresh"
end

function Wounds.stitchesOut(bp, doctor) return doctor > 6 and Wounds.stitches(bp) == "closed" end

local UNDER = { bitten = "getBiteTime", scratched = "getScratchTime", isCut = "getCutTime", deepWounded = "getDeepWoundTime", stitched = "getStitchTime" }

function Wounds.healed(bp)
    for mark, time in pairs(UNDER) do if Wounds.has(bp, mark, time) then return false end end
    return num(function() return bp:getBurnTime() end) <= 0 and num(function() return bp:getFractureTime() end) <= 0
        and not yes(function() return bp:haveGlass() end) and not yes(function() return bp:haveBullet() end)
end

function Wounds.partWounds(bp, doctor)
    local out = {}
    local bandaged = yes(function() return bp:bandaged() end)
    local function add(text, weight, treated) out[#out + 1] = { text = text, weight = weight, care = not treated } end
    if yes(function() return bp:bleeding() end) then add("bleeding", 1.0, bandaged) end
    if Wounds.has(bp, "bitten", "getBiteTime") then add("bitten", 1.0, bandaged) end
    if Wounds.infectedShown(bp, doctor or 0) then add("infected", 0.9, false) end
    if yes(function() return bp:haveBullet() end) then add("bullet inside", 0.9, false) end
    if yes(function() return bp:haveGlass() end) then add("glass inside", 0.8, false) end
    if Wounds.has(bp, "deepWounded", "getDeepWoundTime") then
        add("deep wound", 0.9, bandaged or Wounds.stitches(bp) ~= nil)
    end
    local stitches = Wounds.stitches(bp)
    if stitches then
        add(Wounds.stitchesOut(bp, doctor or 0) and "stitches can come out" or "stitched", 0.5, bandaged or stitches == "closed")
    end
    local fracture = num(function() return bp:getFractureTime() end)
    if fracture > 0 then add("fracture", 0.8, num(function() return bp:getSplintFactor() end) > 0) end
    if num(function() return bp:getBurnTime() end) > 0 then add("burn", 0.6, bandaged) end
    if Wounds.has(bp, "isCut", "getCutTime") then add("cut", 0.6, bandaged) end
    if Wounds.has(bp, "scratched", "getScratchTime") then add("scratch", 0.5, bandaged) end
    if bandaged and num(function() return bp:getBandageLife() end) <= 0 then add("change the bandage", 0.5, false) end
    if bandaged then add(#out == 0 and "healed under its bandage" or "bandaged", 0, true) end
    return out
end

return Wounds
