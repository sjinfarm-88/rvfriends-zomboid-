RVFLimbs = RVFLimbs or {}
local L = RVFLimbs

L.MODULE = "RVFLimbs"
L.LOCATIONS = { "half", "arm_l", "hand_l", "arm_r", "hand_r", "leg_l", "foot_l", "leg_r", "foot_r" }
L.OUTER_LOCATIONS = { "over", "no_hand_l", "no_hand_r", "no_foot_l", "no_foot_r" }

L.SLOTS = {
    { id = "arm_l", tip = "hand_l", kind = "Arm", tipKind = "Hand", side = "L", upperSkin = { "UpperArm_L", "ForeArm_L" }, tipSkin = { "Hand_L" }, mix = "LA", part = "UpperArm_L", order = 20, cap = "manipulation" },
    { id = "arm_r", tip = "hand_r", kind = "Arm", tipKind = "Hand", side = "R", upperSkin = { "UpperArm_R", "ForeArm_R" }, tipSkin = { "Hand_R" }, mix = "RA", part = "UpperArm_R", order = 21, cap = "manipulation" },
    { id = "leg_l", tip = "foot_l", kind = "Leg", tipKind = "Foot", side = "L", upperSkin = { "UpperLeg_L", "LowerLeg_L" }, tipSkin = { "Foot_L" }, mix = "LL", part = "UpperLeg_L", order = 22, cap = "moving" },
    { id = "leg_r", tip = "foot_r", kind = "Leg", tipKind = "Foot", side = "R", upperSkin = { "UpperLeg_R", "LowerLeg_R" }, tipSkin = { "Foot_R" }, mix = "RL", part = "UpperLeg_R", order = 23, cap = "moving" },
}

L.DESIGNS = {
    Rebar = { kinds = { "Arm" }, tier = "crude", half = true, def = { source = true, load = 1, wear = 0.08 } },
    Peg = { kinds = { "Leg" }, tier = "crude", half = true, def = { source = true, load = 1, wear = 0.08 } },
    Hook = { kinds = { "Arm" }, tier = "replacement", half = true, def = { source = true, load = 1, wear = 0.04 } },
    Pylon = { kinds = { "Leg" }, tier = "replacement", half = true, def = { source = true, load = 1, wear = 0.04 } },
    Shell = { kinds = { "Arm", "Leg" }, tier = "medical", def = { load = 3, drain = 0.5, wear = 0.05 } },
    Plate = { kinds = { "Arm", "Leg" }, tier = "military", def = { load = 3, drain = 0.5, wear = 0.05 } },
    Frame = { kinds = { "Arm", "Leg" }, tier = "prototype", def = { load = 3, drain = 0.5, wear = 0.05 } },
    Legend = { kinds = { "Arm", "Leg" }, tier = "legendary", def = { legend = true } },
}

function L.itemType(design, slot)
    return L.MODULE .. "." .. design .. slot.kind .. "_" .. slot.side
end

function L.wornType(design, pieceKind, side)
    return L.MODULE .. ".Worn_" .. design .. pieceKind .. "_" .. side
end

function L.isWorn(fullType)
    return type(fullType) == "string" and fullType:find("^RVFLimbs%.Worn_") ~= nil
end

function L.exists(fullType)
    return getScriptManager():FindItem(fullType) ~= nil
end

function L.slot(id)
    for _, slot in ipairs(L.SLOTS) do
        if slot.id == id then return slot end
    end
end

-- The design fitted in a slot, or nil when the slot holds nothing of ours.
function L.designIn(slot, entry)
    if not entry then return nil end
    for design in pairs(L.DESIGNS) do
        if entry.item == L.itemType(design, slot) then return design end
    end
end

return L
