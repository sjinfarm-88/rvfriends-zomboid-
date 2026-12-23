require "RVFBody/Core"

local B = RVFBody
local A = {}
B.Autodoc = A

A.SHEET = "rvf_autodoc_01_"
A.GAS_TYPE = "Halothane"
A.ODDS = 90
A.FEET = { E = { 1, 0 }, S = { 0, 1 }, W = { -1, 0 }, N = { 0, -1 } }
A.POSES = { "park", "ready", "work1", "work2", "work3", "work4" }
A.PATIENT_FROM_HEAD_TILE = 0.3
A.REACH = 3

A.PHASES = {
    { id = "sleep", secs = 7, poses = { "ready" } },
    { id = "scan", secs = 8, poses = { "work1", "ready", "work4", "ready" } },
    { id = "cut", secs = 10, poses = { "work2", "work3" }, open = true, noise = 25 },
    { id = "set", secs = 12, poses = { "work3", "work4" }, open = true, noise = 20 },
    { id = "close", secs = 8, poses = { "work4", "work1" }, open = true, noise = 12 },
    { id = "wake", secs = 4, poses = { "ready" } },
}

local FACES = { "E", "S", "W", "N" }
local OPPOSITE = { E = "W", W = "E", N = "S", S = "N" }
local HEAD_SUM = { E = 0, S = 0, W = 1, N = 1 }

local function spriteIndex(name)
    return type(name) == "string" and tonumber(name:match("^rvf_autodoc_01_(%d+)$")) or nil
end

function A.parse(name)
    local i = spriteIndex(name)
    if not i or i > 39 then return nil end
    if i < 8 then
        local face = FACES[math.floor(i / 2) + 1]
        return { kind = "table", face = face, head = i % 2 == HEAD_SUM[face] }
    end
    if i < 16 then return { kind = "sleep", face = FACES[i % 4 + 1], on = i >= 12 } end
    return { kind = "robot", face = FACES[i % 4 + 1], pose = A.POSES[math.floor((i - 16) / 4) + 1] }
end

function A.tableSprite(face, head)
    for k, f in ipairs(FACES) do
        if f == face then return A.SHEET .. (2 * (k - 1) + (head and HEAD_SUM[f] or 1 - HEAD_SUM[f])) end
    end
end

function A.sleepSprite(face, on)
    for k, f in ipairs(FACES) do
        if f == face then return A.SHEET .. ((on and 12 or 8) + k - 1) end
    end
end

function A.robotSprite(face, pose)
    for j, p in ipairs(A.POSES) do
        for k, f in ipairs(FACES) do
            if f == face and p == pose then return A.SHEET .. (16 + 4 * (j - 1) + k - 1) end
        end
    end
end

function A.pieceOn(sq, kind)
    local objs = sq and sq:getObjects()
    for i = 0, (objs and objs:size() or 0) - 1 do
        local o = objs:get(i)
        local sprite = o and o:getSprite()
        local piece = sprite and A.parse(sprite:getName())
        if piece and (not kind or piece.kind == kind) then return o, piece end
    end
end

local function at(sq, dx, dy) return getCell():getGridSquare(sq:getX() + dx, sq:getY() + dy, sq:getZ()) end

local function openTo(a, b) return b ~= nil and not a:isWallTo(b) and not a:isWindowTo(b) end

local function headNear(sq)
    for r = 0, 2 do
        for dx = -r, r do
            for dy = -r, r do
                if math.max(math.abs(dx), math.abs(dy)) == r then
                    local s = at(sq, dx, dy)
                    local o, piece = A.pieceOn(s, "table")
                    if o and piece.head then return s, o, piece.face end
                end
            end
        end
    end
end

function A.find(sq)
    local head, table_, face = headNear(sq)
    if not head then return nil, "UI_rvfbody_autodoc_noTable" end
    local fx, fy = A.FEET[face][1], A.FEET[face][2]
    local set = { head = head, table = table_, face = face, foot = at(head, fx, fy) }
    if not A.pieceOn(set.foot, "table") then return nil, "UI_rvfbody_autodoc_noTable" end
    local why = "UI_rvfbody_autodoc_noRobot"
    for _, side in ipairs({ { -fy, fx }, { fy, -fx } }) do
        local s = at(head, side[1], side[2])
        local o, piece = A.pieceOn(s, "robot")
        if o and not set.robot and openTo(head, s) then
            local toTable = A.FEET[piece.face]
            if toTable[1] == -side[1] and toTable[2] == -side[2] then
                set.robot, set.robotFace, set.robotSquare, set.side = o, piece.face, s, side
            else
                why = "UI_rvfbody_autodoc_turnRobot"
            end
        end
    end
    if not set.robot then return set, why end
    for dx = -1, 1 do
        for dy = -1, 1 do
            local s = (dx ~= 0 or dy ~= 0) and at(head, dx, dy)
            local o, piece = A.pieceOn(s or nil, "sleep")
            if o and not set.sleep and openTo(head, s) then set.sleep, set.sleepFace = o, piece.face end
        end
    end
    if not set.sleep then return set, "UI_rvfbody_autodoc_noSleep" end
    for _, d in ipairs({ { -set.side[1], -set.side[2] }, { -fx, -fy }, { 2 * fx, 2 * fy } }) do
        local s = at(head, d[1], d[2])
        if s and not set.step and s:isFree(false) and (d[1] == 2 * fx and d[2] == 2 * fy or openTo(head, s)) then set.step = s end
    end
    if not set.step then return set, "UI_rvfbody_autodoc_noRoom" end
    return set
end

function A.powered(sq)
    return sq:haveElectricity() or (sq:hasGridPower() and sq:getRoom() ~= nil)
end

function A.gas(player)
    local it = player:getInventory():getFirstTypeRecurse(A.GAS_TYPE)
    return it and it:getCurrentUsesFloat() > 0 and it or nil
end

function A.odds() return math.max(5, math.min(100, B.sandbox("AutodocOdds", A.ODDS))) end

function A.refuses(player, rec, set, implantType, mode)
    local def = B.implants[implantType]
    if not def then return "UI_rvfbody_unknown" end
    if def.kind == "bio" then return "UI_rvfbody_autodoc_noGrafts" end
    if mode == "install" then
        local can, why = B.canInstall(rec, implantType)
        if not can then return why end
    end
    if not A.powered(set.robotSquare) then return "UI_rvfbody_autodoc_noPower" end
    if not A.gas(player) then return "UI_rvfbody_autodoc_noGas" end
end

function A.key(sq) return sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ() end

function A.lyingAt(head, face)
    local f = A.FEET[face]
    return head:getX() + 0.5 + f[1] * A.PATIENT_FROM_HEAD_TILE, head:getY() + 0.5 + f[2] * A.PATIENT_FROM_HEAD_TILE, f[1], f[2]
end

return A
