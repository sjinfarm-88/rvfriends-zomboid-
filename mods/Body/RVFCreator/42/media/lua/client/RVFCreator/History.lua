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
end

function H.record()
    if H.busy or not H.stack then return end
    local snap = snapshot()
    if snap == H.stack[H.pos] then return end
    for i = #H.stack, H.pos + 1, -1 do table.remove(H.stack, i) end
    table.insert(H.stack, snap)
    if #H.stack > H.LIMIT then table.remove(H.stack, 1) end
    H.pos = #H.stack
end

local function guarded(fn, ...)
    H.busy = true
    local ok, err = pcall(fn, ...)
    H.busy = false
    if not ok then C.log("history failed: " .. tostring(err)) end
    return ok
end

local function go(i)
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

function H.resetGroup(group)
    if not H.base then return false end
    guarded(P.apply, H.base, { [group] = true })
    H.record()
    return true
end

return H
