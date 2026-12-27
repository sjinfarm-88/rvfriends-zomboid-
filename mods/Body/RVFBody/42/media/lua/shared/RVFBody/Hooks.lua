RVFBody = RVFBody or {}
local B = RVFBody

B.slotListeners = B.slotListeners or {}
local known = {}

function B.onSlotChange(fn)
    table.insert(B.slotListeners, fn)
end

local function stateOf(rec)
    local out = {}
    for slotId in pairs(rec and rec.gone or {}) do out[slotId] = "gone" end
    for slotId, entry in pairs(rec and rec.slots or {}) do
        out[slotId] = (out[slotId] or "") .. tostring(entry.item) .. "/" .. tostring(entry.tier)
    end
    return out
end

function B.noteSlots(username, rec)
    local before, now = known[username] or {}, stateOf(rec)
    known[username] = now
    for _, slotId in ipairs(B.slotOrder) do
        if before[slotId] ~= now[slotId] then
            for _, fn in ipairs(B.slotListeners) do
                local ok, err = pcall(fn, username, slotId, rec)
                if not ok then print("[RVFBody] slot listener failed on " .. slotId .. ": " .. tostring(err)) end
            end
        end
    end
end

--- 0 for a lost limb with nothing in its place, the grade's strength for a working one, nil for the limb you were born with
function B.limbStrength(rec, cap, side)
    for slotId in pairs(rec.gone or {}) do
        local slot = B.slots[slotId]
        if slot and slot.limb and slot.limb.cap == cap and slot.limb.side == side then
            local entry = rec.slots[slotId]
            if not B.isWorking(entry) then return 0 end
            return B.TIERS[B.tierOf(B.implants[entry.item], entry.tier)].eff
        end
    end
end
