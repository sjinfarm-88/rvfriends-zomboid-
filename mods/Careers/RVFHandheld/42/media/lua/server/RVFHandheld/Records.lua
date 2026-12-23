if isClient() then return end
require "RVFHandheld/Bonuses"
require "RVFHandheld/Skills"

local H = RVFHandheld
local Tree = H.Tree
local Server = {}
H.Server = Server

local STORE = "RVFHandheld"
local FLUSH_MS = 1000
local NEW_CHARACTER_SLACK_HOURS = 0.5
local MAX_IMPORT_XP = 1000000

local function people()
    local store = ModData.getOrCreate(STORE)
    store.players = store.players or {}
    return store.players
end

function Server.hoursNow()
    return getGameTime():getWorldAgeHours()
end

local function newRecord(xp)
    return { version = H.VERSION, xp = xp or 0, kills = 0, ranks = {}, picks = {}, areas = {}, hours = 0 }
end

local function xpFromOtherPDA(player)
    if not H.sandbox("ImportOtherPDA", true) then return 0 end
    local old = player:getModData().RPGSkillTree
    local xp = type(old) == "table" and tonumber(old.totalXP) or 0
    return H.clamp(math.floor(xp), 0, MAX_IMPORT_XP)
end

function Server.record(player)
    local name = H.nameOf(player)
    local all = people()
    local record = all[name]
    local hours = player:getHoursSurvived()
    if record and (record.dead or hours + NEW_CHARACTER_SLACK_HOURS < record.hours) then
        local kept = H.clamp(H.sandbox("KeepOnDeath", 0), 0, 100) / 100
        local fresh = newRecord(math.floor(record.xp * kept))
        fresh.imported = true
        record = fresh
    end
    if not record then record = newRecord() end
    if not record.imported then
        record.imported = true
        record.xp = record.xp + xpFromOtherPDA(player)
    end
    record.hours = hours
    all[name] = record
    return record
end

function Server.pointsLeft(player, record)
    return H.pointsEarned(record.xp, H.careerOf(player)) - Tree.pointsSpent(record.ranks)
end

function Server.send(player, command, args)
    if H.isSingle() then
        triggerEvent("OnServerCommand", H.MODULE, command, args)
    else
        sendServerCommand(player, H.MODULE, command, args)
    end
end

local function broadcast(command, args)
    if H.isSingle() then
        triggerEvent("OnServerCommand", H.MODULE, command, args)
    else
        sendServerCommand(H.MODULE, command, args)
    end
end

local function daysUntilReset(player, record)
    if not record.resetDay or H.levelFor(record.xp) <= H.FREE_RESET_LEVEL then return 0 end
    return math.max(0, record.resetDay + H.RESET_DAYS - H.day())
end

local function undoableIds(record)
    local last = record.lastBuy
    if last and Server.hoursNow() - last.hour <= H.UNDO_HOURS then return last.ids end
    return nil
end

function Server.sendState(player)
    local record = Server.record(player)
    local undo = undoableIds(record)
    Server.send(player, "state", { user = H.nameOf(player), xp = record.xp, kills = record.kills, ranks = record.ranks, picks = record.picks,
        undo = undo and #undo or 0, resetDays = daysUntilReset(player, record), resting = H.isResting(),
        lectured = record.lectureDay == H.day() })
end

local waiting = {}

function Server.addXp(player, amount, reason)
    if amount <= 0 then return end
    amount = amount * H.sandbox("XPSpeed", 1)
    local record = Server.record(player)
    local before = H.levelFor(record.xp)
    record.xp = record.xp + amount
    local name = H.nameOf(player)
    local entry = waiting[name] or { player = player, gain = 0, levels = 0 }
    entry.gain = entry.gain + amount
    entry.reason = reason
    entry.levels = entry.levels + H.levelFor(record.xp) - before
    waiting[name] = entry
end

local lastFlush = 0

function Server.flush()
    local now = getTimestampMs()
    if now - lastFlush < FLUSH_MS then return end
    lastFlush = now
    for name, entry in pairs(waiting) do
        waiting[name] = nil
        local record = people()[name]
        if record then
            Server.send(entry.player, "xp", { user = name, xp = record.xp, kills = record.kills, gain = entry.gain, reason = entry.reason,
                levels = entry.levels })
        end
    end
end

function Server.shareRanks(player)
    local record = Server.record(player)
    local name = H.nameOf(player)
    H.setPerson(name, record.ranks, record.picks)
    if RVFCarry then RVFCarry.refresh(player) end
    broadcast("ranks", { user = name, ranks = record.ranks, picks = record.picks })
end

local function giveDevice(player, record)
    if record.hasDevice or not H.sandbox("GiveDevice", true) then return end
    record.hasDevice = true
    local inventory = player:getInventory()
    if inventory:containsTypeRecurse(H.ITEM) then return end
    local item = inventory:AddItem(H.ITEM)
    if item and isServer() then sendAddItemToContainer(inventory, item) end
end

local function hello(player)
    local record = Server.record(player)
    giveDevice(player, record)
    for name, person in pairs(H.people) do
        if name ~= H.nameOf(player) then Server.send(player, "ranks", { user = name, ranks = person.ranks, picks = person.picks }) end
    end
    Server.shareRanks(player)
    Server.sendState(player)
end

local function changed(player)
    Server.shareRanks(player)
    Server.sendState(player)
end

function Server.buy(player, ids)
    local record = Server.record(player)
    local ranks = Tree.buyAll(record.ranks, ids, Server.pointsLeft(player, record))
    if ranks then
        record.ranks = ranks
        record.lastBuy = { ids = ids, hour = Server.hoursNow() }
        changed(player)
    else
        Server.sendState(player)
    end
    return ranks ~= nil
end

function Server.undo(player)
    local record = Server.record(player)
    local ids = undoableIds(record)
    if not ids then return false end
    local ranks = Tree.copy(record.ranks)
    for _, id in ipairs(ids) do
        local left = (ranks[id] or 0) - 1
        ranks[id] = left > 0 and left or nil
    end
    record.ranks, record.lastBuy = ranks, nil
    changed(player)
    return true
end

function Server.reset(player)
    local record = Server.record(player)
    if daysUntilReset(player, record) > 0 or Tree.pointsSpent(record.ranks) == 0 then return false end
    record.ranks, record.picks, record.lastBuy = {}, {}, nil
    record.resetDay = H.day()
    changed(player)
    return true
end

function Server.pickSkills(player, ids)
    local record = Server.record(player)
    if (record.ranks["prof-k0"] or 0) == 0 or record.picks[1] then return false end
    if type(ids) ~= "table" or #ids ~= 2 or ids[1] == ids[2] then return false end
    for _, id in ipairs(ids) do
        if type(id) ~= "string" or H.isBodySkill(id) or not H.skill(id) then return false end
    end
    record.picks = { ids[1], ids[2] }
    changed(player)
    return true
end

local handlers = {}

function Server.listen(commands)
    for name, handler in pairs(commands) do handlers[name] = handler end
end

local function onClientCommand(module, command, player, args)
    if module == H.MODULE and player and handlers[command] then handlers[command](player, type(args) == "table" and args or {}) end
end

Server.listen({
    hello = hello,
    buy = function(player, args) Server.buy(player, args.ids) end,
    undo = Server.undo,
    reset = Server.reset,
    skills = function(player, args) Server.pickSkills(player, args.ids) end,
    lecture = function(player) Server.lecture(player) end,
})

local function onDeath(character)
    if not instanceof(character, "IsoPlayer") then return end
    local record = people()[H.nameOf(character)]
    if record then record.dead = true end
end

Events.OnClientCommand.Add(onClientCommand)
Events.OnCharacterDeath.Add(onDeath)
Events.OnTick.Add(Server.flush)
