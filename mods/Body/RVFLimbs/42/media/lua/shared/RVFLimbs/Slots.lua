require "RVFBody/Content"
require "RVFLimbs/Catalogue"
require "RVFLimbs/Losing"

local L = RVFLimbs
local B = RVFBody

for _, slot in ipairs(L.SLOTS) do
    B.registerSlot(slot.id, { group = "limbs", part = slot.part, order = slot.order, limb = { cap = slot.cap, side = slot.side },
        notYet = function(_, patient) return L.healing(patient, slot) and "UI_RVFLimbs_StumpHealing" or nil end })
end

local function definition(slot, design)
    local def = { slot = slot.id, limb = true, tier = design.tier }
    for key, value in pairs(design.def) do def[key] = value end
    return def
end

for name, design in pairs(L.DESIGNS) do
    for _, slot in ipairs(L.SLOTS) do
        local item = L.itemType(name, slot)
        if L.exists(item) then B.registerImplant(item, definition(slot, design)) end
    end
end

return L
