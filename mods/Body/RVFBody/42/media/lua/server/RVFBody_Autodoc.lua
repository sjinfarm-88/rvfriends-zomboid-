if isClient() then return end
require "RVFBody/Content"
require "RVFBody/Autodoc"
require "RVFBody_Server"

local B = RVFBody
local A, S = B.Autodoc, B.Server
local D = { running = {} }
S.Autodoc = D

local TICK_MS = 250
local LONGEST_STEP = 0.5
local POSE_SECS = 1.6
local NOISE_SECS = 3
local ZOMBIE_WAKES_AT = 1

local function send(args)
    if isServer() then
        sendServerCommand(B.MODULE, "autodoc", args)
    elseif B.Client and B.Client.onAutodoc then
        B.Client.onAutodoc(args)
    end
end

local function setSprite(obj, name)
    if not obj or not name or not obj:getSprite() or obj:getSprite():getName() == name then return end
    obj:setSpriteFromName(name)
    if isServer() then obj:transmitUpdatedSpriteToClients() end
end

local function pose(op, name)
    setSprite(op.set.robot, A.robotSprite(op.set.robotFace, name))
end

function D.start(p, sq, item, slotId, mode)
    if not p or p:isDead() or not sq or p:getVehicle() then return false end
    if math.floor(p:getZ()) ~= sq:getZ() or math.abs(p:getX() - sq:getX()) > A.REACH or math.abs(p:getY() - sq:getY()) > A.REACH then return false end
    local rec = S.record(p)
    local set, why = A.find(sq)
    local implantType = mode == "install" and item and item:getFullType() or (rec.slots[slotId] and rec.slots[slotId].item)
    why = why or A.refuses(p, rec, set, implantType, mode)
    if not why and D.running[A.key(set.head)] then why = "UI_rvfbody_autodoc_busy" end
    if why then
        S.tell(p, why, false)
        return false
    end
    A.gas(p):UseAndSync()
    if mode == "install" then slotId = B.implants[implantType].slot end
    local op = { key = A.key(set.head), set = set, patient = p, name = S.user(p), item = item, slot = slotId, mode = mode,
        implant = implantType, phase = 0, left = 0, sinceNoise = 0 }
    D.running[op.key] = op
    setSprite(set.sleep, A.sleepSprite(set.sleepFace, true))
    S.log(p, "autodoc starts: " .. mode .. " " .. implantType)
    D.nextPhase(op)
    return true
end

function D.nextPhase(op)
    op.phase = op.phase + 1
    local ph = A.PHASES[op.phase]
    if not ph then return D.finish(op) end
    op.left, op.sincePose, op.poseAt = ph.secs, 0, 1
    pose(op, ph.poses[1])
    local h = op.set.head
    local x, y, dx, dy = A.lyingAt(h, op.set.face)
    send({ key = op.key, phase = op.phase, id = op.patient:getOnlineID(), implant = op.implant, mode = op.mode,
        x = x, y = y, z = h:getZ(), dx = dx, dy = dy, bx = op.set.step:getX() + 0.5, by = op.set.step:getY() + 0.5 })
end

local function release(op, why)
    D.running[op.key] = nil
    pose(op, "park")
    setSprite(op.set.sleep, A.sleepSprite(op.set.sleepFace, false))
    send({ key = op.key, phase = 0, id = op.patient:getOnlineID(), why = why })
end

local function tellNews(op)
    if op.news then S.tell(op.patient, op.news, op.good, getItemNameFromFullType(op.implant)) end
end

function D.finish(op)
    release(op)
    S.wound(op.patient, op.slot, not op.ok, true)
    S.log(op.patient, "autodoc done, " .. (op.ok and "well" or "badly"))
    tellNews(op)
end

function D.stop(op, why)
    local ph = A.PHASES[op.phase]
    if ph and ph.id == "wake" then return D.finish(op) end
    release(op, why)
    local p = op.patient
    S.log(p, "autodoc stopped in " .. (ph and ph.id or "?") .. ": " .. why)
    if p:isDead() then return end
    if ph and ph.open then
        S.wound(p, op.slot, true, true)
        S.tell(p, why .. "_open", false)
        tellNews(op)
    else
        S.tell(p, why, false)
    end
end

local function placeImplant(op)
    local there
    if op.mode == "install" then
        there = op.item and op.patient:getInventory():containsRecursive(op.item) and B.canInstall(S.record(op.patient), op.implant)
    else
        local entry = S.record(op.patient).slots[op.slot]
        there = entry and entry.item == op.implant
    end
    if not there then
        D.stop(op, "UI_rvfbody_autodoc_implantGone")
        return false
    end
    local odds = A.odds()
    op.ok = ZombRand(100) < odds
    op.news, op.good = S.changeImplant(op.patient, op.patient, op.item, op.implant, op.slot, op.mode, odds, op.ok)
    return true
end

local function trouble(op)
    local p, set = op.patient, op.set
    if p:isDead() or not p:getCurrentSquare() or (isServer() and getPlayerByOnlineID(p:getOnlineID()) ~= p) then return "UI_rvfbody_autodoc_stopped" end
    if set.robot:getObjectIndex() == -1 or set.table:getObjectIndex() == -1 or set.sleep:getObjectIndex() == -1 then return "UI_rvfbody_autodoc_moved" end
    if not A.powered(set.robotSquare) then return "UI_rvfbody_autodoc_powerCut" end
    if S.zombieNear(p, ZOMBIE_WAKES_AT) then return "UI_rvfbody_autodoc_attacked" end
end

local function step(op, dt)
    local why = trouble(op)
    if why then return D.stop(op, why) end
    local ph = A.PHASES[op.phase]
    op.left, op.sincePose, op.sinceNoise = op.left - dt, op.sincePose + dt, op.sinceNoise + dt
    if #ph.poses > 1 and op.sincePose >= POSE_SECS then
        op.sincePose, op.poseAt = 0, op.poseAt % #ph.poses + 1
        pose(op, ph.poses[op.poseAt])
    end
    if ph.noise and op.sinceNoise >= NOISE_SECS then
        op.sinceNoise = 0
        local r = op.set.robotSquare
        addSound(op.set.robot, r:getX(), r:getY(), r:getZ(), ph.noise, ph.noise)
    end
    if op.left > 0 then return end
    if ph.id == "set" and not placeImplant(op) then return end
    D.nextPhase(op)
end

local lastTick = 0
function D.tick()
    if table.isempty(D.running) then return end
    local now = getTimestampMs()
    if now - lastTick < TICK_MS then return end
    local dt = math.min(LONGEST_STEP, (now - lastTick) / 1000)
    lastTick = now
    local list = {}
    for _, op in pairs(D.running) do table.insert(list, op) end
    for _, op in ipairs(list) do step(op, dt) end
end

function D.stopBy(p, key)
    local op = D.running[tostring(key)]
    if not op or p == op.patient or p:isDead() or p:DistTo(op.patient) > A.REACH then return false end
    D.stop(op, "UI_rvfbody_autodoc_friendStopped")
    return true
end

local function parkLeftover(obj)
    local piece = A.parse(obj:getSprite():getName())
    if not piece then return end
    setSprite(obj, piece.kind == "robot" and A.robotSprite(piece.face, "park") or A.sleepSprite(piece.face, false))
end

local function leftoverSprites()
    local list = {}
    for _, face in ipairs({ "E", "S", "W", "N" }) do
        table.insert(list, A.sleepSprite(face, true))
        for _, p in ipairs(A.POSES) do
            if p ~= "park" then table.insert(list, A.robotSprite(face, p)) end
        end
    end
    return list
end

MapObjects.OnLoadWithSprite(leftoverSprites(), parkLeftover, 5)
Events.OnTick.Add(D.tick)
Events.OnClientCommand.Add(function(module, command, p, args)
    if module == B.MODULE and command == "autodocStop" and p and type(args) == "table" then D.stopBy(p, args.key) end
end)
