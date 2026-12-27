require "RVFBody/Core"

local B = RVFBody
local A = {}
B.Autodoc = A

A.GAS_TYPE = "Halothane"
A.FEET = { E = { 1, 0 }, S = { 0, 1 }, W = { -1, 0 }, N = { 0, -1 } }
A.PATIENT_FROM_HEAD_TILE = 0.3
A.REACH = 3
A.BATTERY_USE = 0.5

-- Tiles on each machine's sheet: 8 for the table, 8 for the table in use, then 4 for every pose of the machine and of its sleep machine.
local TABLE, TABLE_USED, FIRST_POSE = 0, 8, 16
A.MACHINES = {
    robot = { sheet = "rvf_autodoc_01_", odds = 90, oddsOption = "AutodocOdds",
        poses = { "park", "ready", "work1", "work2", "work3", "work4" }, sleepPoses = { "off", "on1", "on2" } },
    field = { sheet = "rvf_autodoc_02_", odds = 85, oddsOption = "AutodocOddsField", battery = true,
        poses = { "park", "ready", "work1", "work2", "work3", "work4" } },
    ring = { sheet = "rvf_autodoc_03_", odds = 95, oddsOption = "AutodocOddsRing", scan = { "scan1", "scan2" },
        poses = { "park", "ready", "scan1", "scan2", "work1", "work2", "work3", "work4" }, sleepPoses = { "off", "on1", "on2" } },
}
A.SHEET = A.MACHINES.robot.sheet

A.PHASES = {
    { id = "sleep", secs = 7, poses = { "ready" } },
    { id = "scan", secs = 8, poses = { "work1", "ready", "work4", "ready" } },
    { id = "cut", secs = 10, poses = { "work2", "work3" }, open = true, noise = 25 },
    { id = "set", secs = 12, poses = { "work3", "work4" }, open = true, noise = 20 },
    { id = "close", secs = 8, poses = { "work4", "work1" }, open = true, noise = 12 },
    { id = "wake", secs = 4, poses = { "ready" } },
}

local FACES = { "E", "S", "W", "N" }
local HEAD_SUM = { E = 0, S = 0, W = 1, N = 1 }
local PIECES = {}

local function faceIndex(face)
    for k, f in ipairs(FACES) do
        if f == face then return k - 1 end
    end
end

local function register(id, m)
    local function add(n, piece)
        piece.machine = id
        PIECES[m.sheet .. n] = piece
    end
    m.firstSleep = FIRST_POSE + 4 * #m.poses
    for k, face in ipairs(FACES) do
        for half = 0, 1 do
            local n, head = 2 * (k - 1) + half, half == HEAD_SUM[face]
            add(TABLE + n, { kind = "table", face = face, head = head })
            add(TABLE_USED + n, { kind = "table", face = face, head = head, used = true })
        end
        for j, pose in ipairs(m.poses) do add(FIRST_POSE + 4 * (j - 1) + k - 1, { kind = "robot", face = face, pose = pose }) end
        for j, pose in ipairs(m.sleepPoses or {}) do add(m.firstSleep + 4 * (j - 1) + k - 1, { kind = "sleep", face = face, pose = pose, on = j > 1 }) end
    end
end
for id, m in pairs(A.MACHINES) do register(id, m) end

function A.parse(name) return PIECES[name] end

function A.pieces() return PIECES end

local function machine(id) return A.MACHINES[id or "robot"] end

function A.tableSprite(face, head, id, used)
    return machine(id).sheet .. ((used and TABLE_USED or TABLE) + 2 * faceIndex(face) + (head and HEAD_SUM[face] or 1 - HEAD_SUM[face]))
end

local function poseSprite(m, first, poses, pose, face)
    for j, p in ipairs(poses) do
        if p == pose then return m.sheet .. (first + 4 * (j - 1) + faceIndex(face)) end
    end
end

-- "on" counts the breaths, so the bellows go up and down.
function A.sleepSprite(face, on, id)
    local m = machine(id)
    if not m.sleepPoses then return nil end
    local breath = type(on) == "number" and on or 0
    return poseSprite(m, m.firstSleep, m.sleepPoses, on and m.sleepPoses[2 + breath % (#m.sleepPoses - 1)] or "off", face)
end

function A.robotSprite(face, pose, id)
    local m = machine(id)
    return poseSprite(m, FIRST_POSE, m.poses, pose, face)
end

function A.posesFor(id, phase)
    return phase.id == "scan" and machine(id).scan or phase.poses
end

function A.pieceOn(sq, kind, id)
    local objs = sq and sq:getObjects()
    for i = 0, (objs and objs:size() or 0) - 1 do
        local o = objs:get(i)
        local sprite = o and o:getSprite()
        local piece = sprite and A.parse(sprite:getName())
        if piece and (not kind or piece.kind == kind) and (not id or piece.machine == id) then return o, piece end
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
                    if o and piece.head then return s, o, piece end
                end
            end
        end
    end
end

local function headOf(sq)
    local _, piece = A.pieceOn(sq)
    if not piece then return end
    local f = A.FEET[piece.face]
    local ways = { f }
    if piece.kind == "table" then
        ways = { piece.head and { 0, 0 } or { -f[1], -f[2] } }
    elseif piece.kind == "sleep" then
        ways = { { f[1] + f[2], f[2] + f[1] }, { f[1] - f[2], f[2] - f[1] } }
    end
    for _, way in ipairs(ways) do
        local s = at(sq, way[1], way[2])
        local o, found = A.pieceOn(s, "table", piece.machine)
        local feet = o and found.head and A.FEET[found.face]
        if feet and (piece.kind ~= "sleep" or way[1] == f[1] + feet[1] and way[2] == f[2] + feet[2]) then return s, o, found end
    end
end

-- The side the machines are modelled for: the left hand of a patient who lies on the back.
function A.leftOf(face)
    local f = A.FEET[face]
    return { f[2], -f[1] }
end

function A.facing(dx, dy)
    for face, f in pairs(A.FEET) do
        if f[1] == dx and f[2] == dy then return face end
    end
end

local function findRobot(set)
    local left = A.leftOf(set.face)
    local s = at(set.head, left[1], left[2])
    local o, piece = A.pieceOn(s, "robot", set.machine)
    if not o or not openTo(set.head, s) then
        local other = A.pieceOn(at(set.head, -left[1], -left[2]), "robot", set.machine)
        return other and "UI_rvfbody_autodoc_otherSide" or "UI_rvfbody_autodoc_noRobot"
    end
    if piece.face ~= A.facing(-left[1], -left[2]) then return "UI_rvfbody_autodoc_turnRobot" end
    set.robot, set.robotFace, set.robotSquare, set.side = o, piece.face, s, left
end

local function findSleep(set)
    if not A.MACHINES[set.machine].sleepPoses then return end
    local f = A.FEET[set.face]
    local s = at(set.head, set.side[1] - f[1], set.side[2] - f[2])
    local o, piece = A.pieceOn(s, "sleep", set.machine)
    if not o or not openTo(set.robotSquare, s) or piece.face ~= set.robotFace then return "UI_rvfbody_autodoc_noSleep_" .. set.machine end
    set.sleep, set.sleepFace = o, piece.face
end

function A.find(sq)
    local head, table_, piece = headOf(sq)
    if not head then head, table_, piece = headNear(sq) end
    if not head then return nil, "UI_rvfbody_autodoc_noTable" end
    local face, id = piece.face, piece.machine
    local fx, fy = A.FEET[face][1], A.FEET[face][2]
    local set = { machine = id, head = head, table = table_, face = face, foot = at(head, fx, fy) }
    set.tableFoot = A.pieceOn(set.foot, "table", id)
    if not set.tableFoot then return nil, "UI_rvfbody_autodoc_noTable" end
    local why = findRobot(set) or findSleep(set)
    if why then return set, why end
    for _, way in ipairs({ { head, -set.side[1], -set.side[2] }, { head, -fx, -fy }, { set.foot, fx, fy } }) do
        local s = at(way[1], way[2], way[3])
        if s and not set.step and s:isFree(false) and openTo(way[1], s) then set.step = s end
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

local function charged(it)
    return it:hasTag(ItemTag.CAR_BATTERY) and it:getCurrentUsesFloat() >= A.BATTERY_USE
end

function A.battery(player, id)
    return machine(id).battery and player:getInventory():getFirstEvalRecurse(charged) or nil
end

function A.odds(id)
    local m = machine(id)
    return math.max(5, math.min(100, B.sandbox(m.oddsOption, m.odds)))
end

function A.refuses(player, rec, set, implantType, mode)
    local def = B.implants[implantType]
    if not def then return "UI_rvfbody_unknown" end
    if def.kind == "bio" then return "UI_rvfbody_autodoc_noGrafts" end
    if mode == "install" then
        local can, why = B.canInstall(rec, implantType, player)
        if not can then return why end
    end
    if not A.powered(set.robotSquare) and not A.battery(player, set.machine) then
        return A.MACHINES[set.machine].battery and "UI_rvfbody_autodoc_noPowerField" or "UI_rvfbody_autodoc_noPower"
    end
    if not A.gas(player) then return "UI_rvfbody_autodoc_noGas" end
end

function A.key(sq) return sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ() end

function A.lyingAt(head, face)
    local f = A.FEET[face]
    return head:getX() + 0.5 + f[1] * A.PATIENT_FROM_HEAD_TILE, head:getY() + 0.5 + f[2] * A.PATIENT_FROM_HEAD_TILE, f[1], f[2]
end

return A
