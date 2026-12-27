local S = dofile("tools/lua-tests/handheld_screen.lua")
local G, sent, shows, drawnText = S.G, S.sent, S.shows, S.drawnText
table.insert(S.roots, 1, "mods/Interface/RVFUI/42/media/lua/client/")
S.mods.RVFUI = true
local H, player = S.loadPDA(), S.player
local UI = RVFUI

H.open()
local device = H.Window.shown
S.wait(2000)
local function draw(name) S.draw(device, name) end
local function clickText(text) S.clickText(device, text) end
local function push(key)
    S.pushKey(device, key)
    draw()
end

draw()
shows("CONNECTING TO THE NETWORK...", "before the server answers the screen says so")
G.fire("OnTick")
G.same(sent[1].command, "hello", "and the PDA asks")

local ranks = { ["haul-a1"] = 3, ["haul-b1"] = 1, ["gun-a1"] = 3, ["gun-a0"] = 2, ["melee-a0"] = 3, ["melee-a1"] = 2, ["melee-k0"] = 1, ["j10"] = 1, ["scav-a0"] = 2 }
local function state(changes)
    changes = changes or {}
    changes.ranks = changes.ranks or ranks
    S.sendState(changes)
    device:stale()
end
state({ user = "Someone else", xp = 5 })
G.same(H.State.ready, false, "another player's state is not ours")
state()
G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 14242, kills = 1206, gain = 1032, reason = "kill", levels = 0 })
G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 14252, kills = 1206, gain = 10, reason = "area", levels = 0 })
draw()
shows("|20|", "Home shows the level")
shows("DAY 42, 2:05 PM", "and the day and the hour")
S.clock24 = true
S.wait(500)
draw()
shows("DAY 42, 14:05", "in the clock the player chose")
S.clock24 = false
push("soft2")
shows("1,206 STOPPED", "Standing shows the kills")
G.same(H.State.points(), 20 - 1 + 1 - 18, "points: one per level, one for the career, less the spent ones")

push("skills")
shows("MARKSMAN", "the tree shows every road")
shows("5 OF 26", "with its points")
clickText("MARKSMAN")
draw()
shows("Steady Hands", "a road's sign opens its perks")
clickText("Steady Hands")
draw()
S.tells("Now: Reload 16% faster.", "a perk says what it does now and what the next rank gives")
clickText("TAKE IT")
G.same(sent[#sent].command, "buy", "the button spends a point")
G.same(sent[#sent].args.ids[1], "gun-a0", "on that perk")
push("ok")
G.same(#sent[#sent].args.ids, 1, "and so does the OK key")

device:showPerk(H.perkById["melee-c2"])
draw()
S.tells("Points still needed on the Brawler road: 1.", "a locked perk says what it needs")
clickText("TAKE ROUTE, 2")
G.same(#sent[#sent].args.ids, 2, "one click takes the route")
device:showPerk(H.perkById["haul-a0"])
draw()
S.tells("Not ready yet: it needs a test in the game first.", "a perk of a later stage says so")

local pictured = {}
for _, name in ipairs(H.ICONS) do pictured[name] = true end
for _, perk in ipairs(H.PERKS) do G.check(pictured[perk.id], "a picture for " .. perk.id) end
for _, road in ipairs(H.ROADS) do G.check(pictured["road-" .. road.id], "a picture for the road " .. road.id) end
for _, page in ipairs({ "home", "map", "body", "rig", "jobs", "radio", "skills", "shop", "bank", "play", "notes", "set" }) do
    for _, key in ipairs(H.Pages[page].keys) do G.check(not key.icon or pictured[key.icon], "a picture for " .. page .. " " .. key.id) end
    G.same(#H.Pages[page].keys, 8, "all eight keys under the glass do something on " .. page)
end

H.SkillPage.selected = nil
draw()
local spot
local stop = H.TreeView.drawStop
H.TreeView.drawStop = function(panel, perk, x, y, ...)
    if perk.id == "medic-a0" then spot = { H.Glass.real(panel, x, y, 0, 0) } end
    return stop(panel, perk, x, y, ...)
end
draw()
H.TreeView.drawStop = stop
G.mouseX, G.mouseY = spot[1], spot[2]
draw("skills-pointing")
G.same(H.TreeView.hover and H.TreeView.hover.id, "medic-a0", "the stop under the mouse is pointed at")
shows("QUICK HANDS", "and the panel tells about it")
device:showPage("home")
device:showPage("skills")
draw()
G.same(H.TreeView.hover, nil, "a mouse that only rests points at nothing after a change of page")
G.mouseX = G.mouseX + 1
draw()
G.same(H.TreeView.hover.id, "medic-a0", "until it moves")
G.mouseX, G.mouseY = nil, nil

push("soft5")
device.box:setText("fuel")
device.box.onTextChange()
draw("skills-found")
shows("Light Foot", "the search finds words of a perk's text")
G.check(not drawnText():find("Steady Hands", 1, true), "and leaves others out")
device.box:setText("")
device.box.onTextChange()

push("soft1")
clickText("TAKE ALL BACK")
draw()
shows("SURE? PRESS AGAIN", "taking everything back asks once more")
clickText("SURE? PRESS AGAIN")
G.same(sent[#sent].command, "reset", "and then does it")
state({ resetDays = 4 })
draw()
shows("RESET IN 4 DAYS", "or says when it can")

state({ resting = true, ranks = { ["prof-c0"] = 1, ["prof-k0"] = 1 } })
push("soft8")
clickText("COOKING")
S.wait(300)
draw()
clickText("WOODWORK")
G.same(table.concat(sent[#sent].args.ids, " "), "Cooking Woodwork", "a specialist picks two skills")
state({ picks = { "Cooking", "Woodwork" }, ranks = { ["prof-c0"] = 1, ["prof-k0"] = 1 } })
draw()
clickText("TEACH NOW")
G.same(sent[#sent].command, "lecture", "the lecture is given from its key")
push("back")
G.same(device.tab, "roads", "the red key goes one step back")

push("home")
state({ resting = true })
push("set")
push("soft4")
shows("The Survivor PDA is on, so the perks of this one rest", "the PDA says when its bonuses rest")

for _, road in ipairs(H.ROADS) do
    H.SkillPage.road = road
    for _, perk in ipairs(road.perks) do
        H.SkillPage.selected = perk
        device:showPage("skills", "roads")
        draw()
    end
end
H.SkillPage.road, H.SkillPage.selected = nil, nil

G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 15000, kills = 1, gain = 800, reason = "skill", levels = 1 })
G.check(G.halo and G.halo:find("PDA level", 1, true), "a new level is told over the head")
state()
G.fire("OnGameStart")
G.check(H.Card.shown ~= nil, "the card is on from the start")
G.fire("OnTick")
S.draw(H.Card.shown, "card")
shows("PDA level 20", "the card shows the level")
local strip = { S.width * 0.3, S.width * 0.72 }
local STATUS_RINGS_RIGHT = 64
G.check(H.Card.shown.x > STATUS_RINGS_RIGHT and H.Card.shown.x + H.Card.shown.width < strip[1], "and stands between the status rings and the compass strip")
local otherCard = ISUIElement:new(28, 28, 330, 100)
local plainRequire = require
function require(name)
    if name == "PRPGE_PlayerCard" then return { card = otherCard } end
    return plainRequire(name)
end
H.modsOn[H.OTHER_PDA] = true
H.Card.shown:place()
G.same(H.Card.shown.y, 136, "it moves under the Survivor PDA's card when that one stands top left")
otherCard:setX(1480)
H.Card.shown:place()
G.same(H.Card.shown.y, 12, "and back up when that one stands somewhere else")
otherCard:setX(28)
otherCard:setVisible(false)
H.Card.shown:place()
G.same(H.Card.shown.y, 12, "or is hidden")
H.modsOn[H.OTHER_PDA], require = nil, plainRequire
S.minimap = ISUIElement:new(1, 17, 206, 206)
H.Card.shown:place()
G.same(H.Card.shown.x .. " " .. H.Card.shown.y, "215 12", "it stands beside the game's minimap when that one is top left")
S.minimap:setWidth(600)
H.Card.shown:place()
G.same(H.Card.shown.x .. " " .. H.Card.shown.y, "80 231", "or under a wide one, clear of the compass")
S.minimap:setX(1900)
H.Card.shown:place()
G.same(H.Card.shown.x .. " " .. H.Card.shown.y, "80 12", "and in its corner when the minimap is elsewhere")
S.minimap = nil

G.check(UI.Settings.page("handheld").id == "handheld", "RVF UI's settings window has a page for the card")
local item = { classes = { InventoryItem = true }, getFullType = function() return H.ITEM end }
local options = {}
G.fire("OnFillInventoryObjectContextMenu", 0, { addOption = function(_, text) options[#options + 1] = text end }, { { items = { item } } })
G.same(options[1], "Open RVF PDA", "a right click on the device opens it")

local written, print_ = {}, print
function print(text)
    if text:find("[RVFHandheld]", 1, true) then written[#written + 1] = text end
end
H.Window.close()
H.Window.close()
H.open("home")
device:showPage("skills")
device:showPage("skills")
G.fire("OnGameStart")
print = print_
G.check(written[1]:find("PDA closed: ", 1, true) ~= nil, "the log says when the PDA closes")
G.same(written[2], "[RVFHandheld] PDA opened: home", "and when it opens, with its page, after one line for one close")
G.same(written[3], "[RVFHandheld] PDA page: skills", "and a change of page once")
G.check(written[4]:find("settings: BonusStrength=", 1, true) ~= nil and #written == 4, "and the settings at the start")
G.same(#S.missing, 0, "every text is there " .. table.concat(S.missing, " "))
G.finish()
