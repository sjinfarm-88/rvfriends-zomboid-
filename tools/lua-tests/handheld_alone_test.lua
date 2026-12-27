local S = dofile("tools/lua-tests/handheld_screen.lua")
local G = S.G
local MOD = "mods/Careers/RVFHandheld/42/"

local MAY_NAME = { RVFUI = { Look = true, Float = true, State = true, Tab = true, Way = true }, RVFCarry = { Carry = true, Records = true, Perks = true } }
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
S.draw(window)
G.check(window.onScreen and window:getIsVisible(), "the PDA opens in its own window")
G.same(window.width .. "x" .. window.height, "2560x1440", "as large as the screen allows")
G.fire("OnTick")
G.check(not H.Card.shown:getIsVisible(), "the card makes room while it is open")
S.shows("RVF-3 SIGNAL RACK", "the first time it wakes up with its name")
S.wait(2000)
S.draw(window)
S.shows("YOU", "then Home is there")
S.pushKey(window, "skills")
S.draw(window)
S.shows("MARKSMAN", "the Skills key opens the tree")
S.pushKey(window, "soft5")
S.draw(window)
G.check(window.box:getIsVisible(), "with its search box")

S.pushKey(window, "set")
S.pushKey(window, "soft2")
S.draw(window)
S.shows("FADE WHEN IDLE", "the settings of the card have their page")
G.check(not window.box:getIsVisible(), "without the search box")
S.clickText(window, "LARGE")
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
S.pushKey(window, "soft1")
S.draw(window)
S.clickText(window, "SMALL")
S.draw(window)
G.same(window.width .. "x" .. window.height, "1792x1008", "the rack can be made smaller")
S.wait(2000)
G.fire("OnTick")
H.Machine.load()
G.same(H.Machine.now.size, "small", "and stays so")
local x, y = window.x, window.y
G.same(x .. " " .. y, "384 216", "in the middle of the screen")
mouse(x + 70, y + 500)
window:onMouseDown(70, 500)
mouse(x - 30, y + 550)
window:onMouseMove()
window:onMouseUp()
G.same(window.x .. " " .. window.y, (x - 100) .. " " .. (y + 50), "its case drags the window")
local gx, gy = H.Rack.glass(window, "main")
window:onMouseDown(gx + 400, gy + 500)
G.check(not window.moving, "its glass does not")
window:onMouseUp()
mouse(-5000, -5000)
window:onMouseDown(70, 500)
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
S.pushKey(window, "handle")
G.check(not H.Window.isOpen(), "and so does the carrying handle")
G.same(window.Type, "ISLiteratureUI", "Viewpoint knows the window by one of the game's own names and frees the mouse")

H.open()
G.fire("OnPlayerDeath", S.player)
G.check(not window.onScreen and H.Window.shown == nil, "a new character gets a new window")

for _, size in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 3840, 2160 } }) do
    S.width, S.height = size[1], size[2]
    H.open("skills")
    local w = H.Window.shown
    S.draw(w)
    G.check(w.x >= 0 and w.y >= 0 and w.x + w.width <= S.width and w.y + w.height <= S.height, "it fits a screen " .. S.width .. " wide")
    G.fire("OnPlayerDeath", S.player)
end

local Look = H.Look
G.same(Look.fit("Short", 500), "Short", "a text that fits stays whole")
local fitted = Look.fit("A name that is much too long for its box", 200)
G.check(fitted:sub(-3) == "..." and Look.textWidth(fitted) <= 200, "one that doesn't is cut to size")
G.same(#S.missing, 0, "every text is there " .. table.concat(S.missing, " "))
G.finish()
