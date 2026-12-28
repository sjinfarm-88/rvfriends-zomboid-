require "RVFHandheld/Look"
require "RVFHandheld/Bonuses"
require "RVFHandheld/Skills"
require "RVFHandheld/Actions"
require "RVFHandheld/Combat"

local H = RVFHandheld
local Tree = H.Tree
if H.State then return end

local State = { xp = 0, kills = 0, ranks = {}, picks = {}, undo = 0, resetDays = 0, resting = false, lectured = false, ready = false,
    log = {}, logTimes = {}, heard = 0, gains = {}, version = 0 }
H.State = State

local LOG_LINES = 12
local ASK_AGAIN_MS = 5000

local plainTexts = {}

function H.text(key, ...)
    if select("#", ...) > 0 then return getText("UI_RVFHandheld_" .. key, ...) end
    plainTexts[key] = plainTexts[key] or getText("UI_RVFHandheld_" .. key)
    return plainTexts[key]
end

function H.count(key, number, shown)
    if number == 1 then return H.text(key .. "One") end
    return H.text(key, shown or tostring(number))
end

function H.keyOf(perk)
    return (perk.id:gsub("-", "_"))
end

function H.perkName(perk)
    return H.text(H.keyOf(perk))
end

local perkTexts = {}

function H.perkText(perk, rank)
    local cached = perk.id .. (rank or 0)
    perkTexts[cached] = perkTexts[cached] or (H.text(H.keyOf(perk) .. "_text"):gsub("{(.-)}", function(numbers)
        if not rank then return (numbers:gsub("|", "/")) end
        local list = {}
        for number in numbers:gmatch("[^|]+") do list[#list + 1] = number end
        return list[math.min(rank, #list)]
    end))
    return perkTexts[cached]
end

function State.send(command, args)
    local player = H.player()
    if player then sendClientCommand(player, H.MODULE, command, args or {}) end
end

local send = State.send

function State.points()
    local player = H.player()
    if not player then return 0 end
    return H.pointsEarned(State.xp, H.careerOf(player)) - Tree.pointsSpent(State.ranks)
end

function State.buy(ids) send("buy", { ids = ids }) end
function State.undoLast() send("undo") end
function State.reset() send("reset") end
function State.pickSkills(ids) send("skills", { ids = ids }) end
function State.lecture() send("lecture") end

function State.note(text)
    State.heard = State.heard + 1
    table.insert(State.log, 1, text)
    table.insert(State.logTimes, 1, H.clock and H.clock() or "")
    State.log[LOG_LINES + 1], State.logTimes[LOG_LINES + 1] = nil, nil
end

function State.tell(text)
    State.note(text)
    local player = H.player()
    if player then HaloTextHelper.addGoodText(player, text) end
end

local receive = {}

function receive.state(args)
    State.xp, State.kills, State.ranks, State.picks = args.xp, args.kills, args.ranks, args.picks
    State.undo, State.resetDays, State.resting, State.lectured = args.undo, args.resetDays, args.resting, args.lectured
    State.ready = true
    State.version = State.version + 1
end

function receive.xp(args)
    State.xp, State.kills = args.xp, args.kills
    State.lastGain = { amount = args.gain, reason = args.reason, at = getTimestampMs() }
    State.note(H.text("gain_" .. tostring(args.reason), H.groupDigits(math.max(1, args.gain + 0.5))))
    if args.levels > 0 then
        local text = H.text("LevelUp", tostring((H.levelFor(State.xp))))
        State.levelUpAt = getTimestampMs()
        State.tell(text)
    end
end

function receive.lecture(args)
    local skill = H.skill(args.skill)
    local text = H.text("LectureHeard", args.from, skill and skill.name or args.skill)
    State.tell(text)
end

function State.listen(more)
    for command, handler in pairs(more) do receive[command] = handler end
end

local function onServerCommand(module, command, args)
    if module ~= H.MODULE then return end
    if command == "ranks" then
        H.setPerson(args.user, args.ranks, args.picks)
        return
    end
    local player = H.player()
    if receive[command] and player and args.user == H.nameOf(player) then receive[command](args) end
end

local askAt = 0

local function askServer()
    if State.ready then return end
    local player, now = H.player(), getTimestampMs()
    if not player or player:isDead() or now < askAt then return end
    askAt = now + ASK_AGAIN_MS
    send("hello")
end

local function onNewCharacter()
    State.ready = false
    askAt = 0
end

function H.open(page)
    H.Window.open(page)
end

function H.isScreenCovered()
    return H.Window.isOpen() or RVFUI ~= nil and RVFUI.screenCovered ~= nil and RVFUI.screenCovered()
end

local function isDevice(entry)
    local item = type(entry) == "table" and entry.items and entry.items[1] or entry
    return instanceof(item, "InventoryItem") and item:getFullType() == H.ITEM
end

local function addMenu(_, context, items)
    for _, entry in ipairs(items) do
        if isDevice(entry) then
            context:addOption(H.text("OpenHome"), nil, function() H.open("home") end)
            context:addOption(H.text("OpenBoard"), nil, function() H.open("jobs") end)
            context:addOption(H.text("OpenTree"), nil, function() H.open("skills") end)
            return
        end
    end
end

local function onKey(key)
    if key <= 0 or key ~= H.options.openKey then return end
    local player = H.player()
    if not player or player:isDead() then return end
    if H.Window.isOpen() then H.Window.close() else H.open() end
end

local function readOptions()
    local options = PZAPI.ModOptions:getOptions(H.MODULE)
    H.options.openKey = options:getOption("openKey"):getValue()
    H.options.showCard = options:getOption("showCard"):getValue() == true
    H.options.textSize = options:getOption("textSize"):getValue()
    if H.Card then H.Card.ensure() end
end

local function addOptions()
    local options = PZAPI.ModOptions:create(H.MODULE, "RVF PDA")
    options:addKeyBind("openKey", H.text("OptionKey"), Keyboard.KEY_NONE)
    options:addTickBox("showCard", H.text("OptionCard"), true)
    local size = options:addComboBox("textSize", H.text("OptionText"))
    for i, name in ipairs({ "Auto", "Small", "Medium", "Large" }) do size:addItem(H.text("Text" .. name), i == 1) end
    options.apply = readOptions
end

addOptions()
Events.OnGameStart.Add(readOptions)
Events.OnServerCommand.Add(onServerCommand)
Events.OnTick.Add(askServer)
Events.OnCreatePlayer.Add(onNewCharacter)
Events.OnFillInventoryObjectContextMenu.Add(addMenu)
Events.OnKeyPressed.Add(onKey)
