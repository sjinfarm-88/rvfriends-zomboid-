local S = dofile("tools/lua-tests/handheld_screen.lua")
local G = S.G
local MOD = "mods/Careers/RVFHandheld/42/"

local MAY_NAME = { RVFUI = { Look = true, Float = true, State = true, Tab = true }, RVFCarry = { Carry = true, Records = true, Perks = true } }
local ties = {}
for path in io.popen("find " .. MOD .. "media/lua -name '*.lua'"):lines() do
    local file = path:match("([^/]+)%.lua$")
    for name in io.open(path):read("*a"):gmatch("RVF%u%w*") do
        if not name:find("^RVFHandheld") and not (MAY_NAME[name] and MAY_NAME[name][file]) then ties[#ties + 1] = file .. " names " .. name end
    end
end
G.same(table.concat(ties, ", "), "", "only the files that ask first name another mod of ours")
G.check(not io.open(MOD .. "mod.info"):read("*a"):find("require="), "the game asks for no other mod")

local H = S.loadPDA()
dofile(MOD .. "media/lua/server/RVFHandheld/Carry.lua")
G.same(table.concat(S.notFound, " "), "", "no file of another mod is asked for")
G.same(H.Tab, nil, "without RVF UI there is no tab")
G.same(H.Tree.lock({}, H.perkById["nomad-a2"]), "mod", "without RVF Carry its perks stay shut")

G.fire("OnGameStart")
G.fire("OnTick")
S.sendState({ ranks = { ["gun-a0"] = 1 } })
G.fire("OnTick")
G.check(H.Card.shown:getIsVisible(), "the card stands on the screen")

H.open()
local window = H.Window.shown
G.check(window.onScreen and window:getIsVisible(), "the PDA opens in its own window")
G.same(window.width, math.floor(2560 * 0.62), "which takes about two thirds of the screen")
G.fire("OnTick")
G.check(not H.Card.shown:getIsVisible(), "the card makes room while it is open")
S.draw(window, "alone-home")
S.shows("Level 20", "Home is there")
S.clickText(window, "Perks")
S.draw(window, "alone-tree")
S.shows("Marksman", "and the tree")
G.check(window.searchBox:getIsVisible(), "with its search box")

S.clickText(window, "Settings")
S.draw(window, "alone-settings")
S.shows("Fade when nothing changes", "and the settings of the card")
G.check(not window.searchBox:getIsVisible(), "without the search box")
S.clickText(window, "Large")
S.clickText(window, "60%")
G.same(H.Card.settings.size .. H.Card.settings.opacity, "large60", "a click changes them")
S.wait(2000)
G.fire("OnTick")
H.Card.settings = {}
H.Card.load()
G.same(H.Card.settings.size .. H.Card.settings.opacity .. tostring(H.Card.settings.fade), "large60true", "and they are kept in a file")
H.Card.shown:place()
G.same(H.Card.shown.width, math.floor(250 * 24 / 18 * 1.25 + 0.5), "the card grows")

local function mouse(x, y) G.screenX, G.screenY = x, y end
function getMouseX() return G.screenX end
function getMouseY() return G.screenY end
local x, y = window.x, window.y
mouse(x + 5, y + 5)
window:onMouseDown(5, 5)
mouse(x - 95, y + 55)
window:onMouseMove()
window:onMouseUp()
G.same(window.x .. " " .. window.y, (x - 100) .. " " .. (y + 50), "its frame drags the window")
window:onMouseDown(300, 300)
G.check(not window.moving, "its glass does not")
mouse(-5000, -5000)
window:onMouseDown(5, 5)
window:onMouseMove()
window:onMouseUp()
G.same(window.x .. " " .. window.y, "0 0", "and it stays on the screen")

G.check(window:isKeyConsumed(Keyboard.KEY_ESCAPE) and not window:isKeyConsumed(Keyboard.KEY_TAB), "it takes only Esc from the game")
window:onKeyRelease(Keyboard.KEY_ESCAPE)
G.check(not H.Window.isOpen(), "Esc closes it")
H.options.openKey = 40
G.fire("OnKeyPressed", 40)
G.check(H.Window.isOpen(), "the key opens it")
G.fire("OnKeyPressed", 40)
G.check(not H.Window.isOpen(), "and closes it")
H.open("home")
S.draw(window)
S.clickText(window, "Close")
G.check(not H.Window.isOpen(), "and so does its button")
G.same(window.Type, "ISLiteratureUI", "Viewpoint knows the window by one of the game's own names and frees the mouse")

H.open()
G.fire("OnPlayerDeath", S.player)
G.check(not window.onScreen and H.Window.shown == nil, "a new character gets a new window")

for _, size in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3840, 2160 } }) do
    S.width, S.height = size[1], size[2]
    H.open("perks")
    local w = H.Window.shown
    G.check(w.x >= 0 and w.y >= 0 and w.x + w.width <= S.width and w.y + w.height <= S.height, "it fits a screen " .. S.width .. " wide")
    S.draw(w, "alone-" .. S.width)
    G.fire("OnPlayerDeath", S.player)
end

local Look = H.Look
G.same(Look.fit("Short", 500), "Short", "a text that fits stays whole")
local fitted = Look.fit("A name that is much too long for its box", 200)
G.check(fitted:sub(-3) == "..." and Look.textWidth(fitted) <= 200, "one that doesn't is cut to size")
G.same(#S.missing, 0, "every text is there " .. table.concat(S.missing, " "))
G.finish()
