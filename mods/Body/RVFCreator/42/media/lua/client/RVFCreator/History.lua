require "RVFCreator/Core"
require "RVFCreator/Presets"

local C = RVFCreator
local P = C.Presets
local H = {}
C.History = H

H.LIMIT = 60

local function snapshot()
    return P.encode(P.capture("-"))
end

function H.reset()
    H.base = P.capture("-")
    H.stack = { P.encode(H.base) }
    H.pos = 1
    H.naming = nil
end

local function push(snap, naming)
    for i = #H.stack, H.pos + 1, -1 do table.remove(H.stack, i) end
    table.insert(H.stack, snap)
    if #H.stack > H.LIMIT then table.remove(H.stack, 1) end
    H.pos = #H.stack
    H.naming = naming
end

function H.record()
    if H.busy or not H.stack then return end
    local snap = snapshot()
    if snap ~= H.stack[H.pos] then push(snap) end
end

function H.recordName()
    if H.busy or not H.stack then return end
    local preset = P.decode(H.stack[H.pos])
    preset.first, preset.last = P.names()
    local snap = P.encode(preset)
    if snap == H.stack[H.pos] then return end
    if H.naming and H.pos == #H.stack then H.stack[H.pos] = snap else push(snap, true) end
end

local function guarded(fn, ...)
    H.busy = true
    local ok, err = pcall(fn, ...)
    H.busy = false
    if not ok then C.log("history failed: " .. tostring(err)) end
    return ok
end

local function go(i)
    H.naming = nil
    if guarded(P.apply, P.decode(H.stack[i])) then H.pos = i end
end

function H.sync()
    if H.stack then H.stack[H.pos] = snapshot() end
end

function H.canUndo()
    return H.stack ~= nil and H.pos > 1
end

function H.canRedo()
    return H.stack ~= nil and H.pos < #H.stack
end

function H.undo()
    if not H.canUndo() then return false end
    go(H.pos - 1)
    return true
end

function H.redo()
    if not H.canRedo() then return false end
    go(H.pos + 1)
    return true
end

function H.resetTo(parts)
    if not H.base then return false end
    local want = {}
    for _, part in ipairs(parts) do want[part] = true end
    return guarded(P.apply, H.base, want)
end

return H
