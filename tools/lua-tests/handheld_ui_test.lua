local S = dofile("tools/lua-tests/handheld_screen.lua")
local G, sent, shows, drawnText = S.G, S.sent, S.shows, S.drawnText
table.insert(S.roots, 1, "mods/Interface/RVFUI/42/media/lua/client/")
S.mods.RVFUI = true
local H, player = S.loadPDA(), S.player
local UI = RVFUI

local tab = UI.byId.handheld
G.check(tab ~= nil, "the PDA is a tab of RVF UI")
local device = tab.create(player, 90, 90, 2380, 1240)
device.controls = { addControl = function() end, placeControl = function(box, x, y, w, h) box:setX(x) box:setY(y) box:setWidth(w) box:setHeight(h) end }
local function draw(name) S.draw(device, name) end
local function clickText(text) S.clickText(device, text) end

tab.onShow(device)
draw()
shows("Connecting to the network...", "before the server answers the screen says so")
G.fire("OnTick")
G.same(sent[1].command, "hello", "and the PDA asks")

local ranks = { ["haul-a1"] = 3, ["haul-b1"] = 0, ["gun-a1"] = 3, ["gun-a0"] = 2, ["gun-c1"] = nil, ["melee-a0"] = 3, ["melee-a1"] = 2, ["melee-k0"] = 1, ["j10"] = 1,
    ["scav-a0"] = 2 }
ranks["haul-b1"] = 1
local function state(changes)
    changes = changes or {}
    changes.ranks = changes.ranks or ranks
    S.sendState(changes)
end
state({ user = "Someone else", xp = 5 })
G.same(H.State.ready, false, "another player's state is not ours")
state()
G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 14242, kills = 1206, gain = 1032, reason = "kill", levels = 0 })
G.fire("OnServerCommand", H.MODULE, "xp", { user = "Rex", xp = 14252, kills = 1206, gain = 10, reason = "area", levels = 0 })
draw("home")
shows("Level 20", "Home shows the level")
shows("1,206 zombies stopped", "and the kills")
shows("Center Mass", "and what the perks do")
shows("+10 XP for a new area", "and what gave XP lately")
shows("+1,032 XP for zombies stopped", "with commas in large numbers")
G.same(H.State.points(), 20 - 1 + 1 - 18, "points: one per level, one for the career, less the spent ones")

clickText("Open the perk tree")
draw("tree")
shows("Marksman", "the tree shows every road")
shows("5 of 26", "with its points")
clickText("Marksman")
draw("road")
shows("Steady Hands", "a road's sign opens its perks")
shows("Junctions with other roads", "and its junctions")
clickText("Steady Hands")
draw()
shows("Now: Reload 16% faster.", "a perk says what it does now")
shows("Next: Reload 25% faster.", "and what the next rank gives")
clickText("Spend 1 point")
G.same(sent[#sent].command, "buy", "the button spends a point")
G.same(sent[#sent].args.ids[1], "gun-a0", "on that perk")

device:showPerk(H.perkById["melee-c2"])
draw()
shows("Points still needed on the Brawler road: 1.", "a locked perk says what it needs")
clickText("Take the whole route")
G.same(#sent[#sent].args.ids, 2, "one click takes the route")
device:showPerk(H.perkById["haul-a0"])
draw()
shows("Not ready yet: it needs a test in the game first.", "a perk of a later stage says so")

local pictured = {}
for _, name in ipairs(H.ICONS) do pictured[name] = true end
for _, perk in ipairs(H.PERKS) do G.check(pictured[perk.id], "a picture for " .. perk.id) end
for _, road in ipairs(H.ROADS) do G.check(pictured["road-" .. road.id], "a picture for the road " .. road.id) end

device:showRoad(nil)
H.PerkPage.selected = nil
draw()
for _, hit in ipairs(device.hits) do
    if hit.perk == "medic-a0" then G.mouseX, G.mouseY = hit.x + hit.w / 2, hit.y + hit.h / 2 end
end
draw("pointing")
local _, times = drawnText():gsub("Quick Hands|", "")
G.same(times, 2, "the stop under the mouse shows its name, and the panel too")
G.same(H.TreeView.hover.id, "medic-a0", "and only that stop is pointed at")
device:showPage("perks")
draw()
G.same(H.TreeView.hover, nil, "a mouse that only rests points at nothing after a change of page")
G.mouseX = G.mouseX + 1
draw()
G.same(H.TreeView.hover.id, "medic-a0", "until it moves")
G.mouseX, G.mouseY = nil, nil
device:pick(H.perkById["haul-a0"])
H.PerkPage.setSearch("fuel")
draw("search")
G.check(H.PerkPage.matches["haul-a1"], "the search finds words of a perk's text")
G.check(not H.PerkPage.matches["gun-a1"], "and leaves others out")
H.PerkPage.setSearch("")

draw()
clickText("Take all back")
draw()
shows("Sure? Click again", "taking everything back asks once more")
clickText("Sure? Click again")
G.same(sent[#sent].command, "reset", "and then does it")
state({ resetDays = 4 })
draw()
shows("Take back in 4 days", "or says when it can")

state({ ranks = {} })
device:showPage("home")
draw("fresh")
shows("Good first perks", "without perks Home names some to start with")
clickText("Quick Hands")
G.same(H.PerkPage.selected.id, "medic-a0", "and a click opens one")
state({ resting = true, ranks = { ["prof-c0"] = 1, ["prof-k0"] = 1 } })
device:showPage("home")
draw("resting")
G.check(drawnText():find("The Survivor PDA is on too.", 1, true) ~= nil, "Home says why the bonuses rest")
clickText("Give today's lecture")
G.same(sent[#sent].command, "lecture", "the lecture is given from Home")
clickText("Cooking")
draw()
clickText("Woodwork")
G.same(table.concat(sent[#sent].args.ids, " "), "Cooking Woodwork", "a specialist picks two skills")

for _, road in ipairs(H.ROADS) do
    device:showPage("perks")
    device:showRoad(road)
    for _, perk in ipairs(road.perks) do
        H.PerkPage.selected = perk
        draw()
    end
end
device:showRoad(nil)
for _, perk in ipairs(H.PERKS) do
    H.PerkPage.selected = perk
    draw()
end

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
H.open("settings")
G.check(not H.Window.isOpen(), "with RVF UI on, no window of our own opens")

local item = { classes = { InventoryItem = true }, getFullType = function() return H.ITEM end }
local options = {}
G.fire("OnFillInventoryObjectContextMenu", 0, { addOption = function(_, text) options[#options + 1] = text end }, { { items = { item } } })
G.same(options[1], "Open RVF PDA", "a right click on the device opens it")

local written, print_ = {}, print
function print(text)
    if text:find("[RVFHandheld]", 1, true) then written[#written + 1] = text end
end
tab.onHide(device)
tab.onHide(device)
tab.onShow(device, { page = "home" })
device:showPage("perks")
device:showPage("perks")
G.fire("OnGameStart")
print = print_
G.check(written[1]:find("PDA closed: ", 1, true) ~= nil, "the log says when the PDA closes")
G.same(written[2], "[RVFHandheld] PDA opened: home", "and when it opens, with its page, after one line for one close")
G.same(written[3], "[RVFHandheld] PDA page: perks", "and a change of page once")
G.check(written[4]:find("settings: BonusStrength=", 1, true) ~= nil and #written == 4, "and the settings at the start")
G.same(#S.missing, 0, "every text is there " .. table.concat(S.missing, " "))
G.finish()
