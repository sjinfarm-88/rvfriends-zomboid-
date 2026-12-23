RVFUI = RVFUI or {}
if RVFUI.Thermal then return RVFUI.Thermal end

local Thermal = { MODULE = "RVFUI", COMMAND = "warmth", MIN_GAP_MS = 900, PARTS = 17 }
RVFUI.Thermal = Thermal

function Thermal.sample(thermos)
    local nodes = {}
    for i = 0, Thermal.PARTS - 1 do
        local node = thermos:getNodeForType(BodyPartType.FromIndex(i))
        if node then
            nodes[i + 1] = { skin = node:getSkinCelcius(), warmth = node:getInsulationUI(), wind = node:getWindresistUI(),
                bodyWet = node:getBodyWetness(), clothWet = node:getClothingWetness(), surface = node:getSkinSurface() }
        end
    end
    return {
        nodes = nodes,
        actions = thermos:getTimedActionTimeModifier(),
        coldDelta = thermos:getCatchAColdDelta(),
        energy = thermos:getEnergyMultiplier(),
        fluids = thermos:getFluidsMultiplier(),
        fatigue = thermos:getFatigueMultiplier(),
        chevrons = thermos:thermalChevronCount(),
        up = thermos:thermalChevronUp(),
    }
end

return Thermal
