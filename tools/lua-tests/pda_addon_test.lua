local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Careers/RVFPDA/42/media/lua/"

-- Stand-ins for the Survivor PDA modules our mod builds on (their tables as its code uses them)
local stories = { STORIES = { attic = { start = "s1", steps = {} } } }
local traders = {
    SELLS = { EN = { { item = "Base.Screws", price = 3, stock = { 5, 15 }, tier = 1 } }, SV = {}, SC = {}, TC = {} },
    BUYS = { EN = {}, SC = {} },
    MISSIONS = { EN = {}, SV = {}, SC = {} },
}
local pool = { DEFAULT = { sells = { EN = { { item = "Base.Screws" } } }, buys = { EN = {} } } }
function pool.Copy(list) local out = {} for i, e in ipairs(list) do out[i] = { item = e.item, price = e.price } end return out end
local storyServer = { HOOKS = {}, users = {}, hours = 72 }
function storyServer.Hours() return storyServer.hours end
function storyServer.Data() return { users = storyServer.users } end
function storyServer.User(d, u) d.users[u] = d.users[u] or { list = {}, started = {} } return d.users[u] end
function storyServer.Find(b, mid) for _, m in ipairs(b.list) do if m.mid == mid then return m end end end
function storyServer.Start(u, id)
    local b = storyServer.User(storyServer.Data(), u)
    local m = { mid = #b.list + 1, st = id, state = "active", step = "s1", h0 = storyServer.hours }
    b.list[#b.list + 1] = m
    b.started[id] = 1
    storyServer.HOOKS.rvf_pick(u, m, "s1")
    return m
end
local pda = { DOCK = {}, P = nil }

local modules = { PRPGE_StoryData = stories, PRPGE_TradersData = traders, PRPGE_TraderPool = pool,
    PRPGE_StoryServer = storyServer, PRPGE_PDA = pda }
local loaded = {}
function require(name)
    if modules[name] then return modules[name] end
    if loaded[name] ~= nil then return loaded[name] end
    for _, side in ipairs({ "shared/", "server/", "client/" }) do
        local f = io.open(MOD .. side .. name .. ".lua")
        if f then
            f:close()
            loaded[name] = dofile(MOD .. side .. name .. ".lua") or true
            return loaded[name]
        end
    end
    error("module not found: " .. name)
end

local items = { ["Base.Jumpstarter"] = true, ["Base.TinnedBeans"] = true, ["Base.WaterBottle"] = true, ["Base.Wrench"] = true }
function getScriptManager()
    return { FindItem = function(_, t) return items[t] and {} or nil end, getVehicle = function() return nil end }
end
function ZombRandFloat(a, b) return (a + b) / 2 end
function isMultiplayer() return false end
local replies = {}
function triggerEvent(name, module, command, args) replies[#replies + 1] = { module = module, command = command, args = args } end

require("RVFPDA_Traders")
G.same(#traders.SELLS.EN, 2, "the mechanic gets the one mod item this game has")
G.same(traders.SELLS.EN[2].item, "Base.Jumpstarter", "it is added after the PDA's own entries")
G.same(#pool.DEFAULT.sells.EN, 2, "and to the list the PDA puts back at game start")
G.same(#traders.MISSIONS.EN, 1, "a job is added only for an item the game has")
require("RVFPDA_Traders")
G.same(#traders.SELLS.EN, 2, "loading twice adds nothing twice")

require("RVFPDA_Missions")
local road, manual = 0, 0
for id, st in pairs(stories.STORIES) do
    if id:find("^rvf_") then
        if st.manual then manual = manual + 1 else road = road + 1 end
        G.check(st.steps.s1.hook == "rvf_pick" and st.steps.go.hook == "rvf_arm", id .. " uses our hooks")
        G.check(st.steps.go.next.to == "lost" and st.steps.found.finish == "done", id .. " ends found or lost")
        G.check(st.steps.s1.deliver == true, id .. " first mail is marked as a delivery, so the PDA draws only its two answers")
    end
end
G.same(road, 12, "road missions")
G.same(manual, 6, "career missions started by our server only")

local json = io.open(MOD .. "shared/Translate/EN/UI.json"):read("*a")
local missing = {}
for id in pairs(stories.STORIES) do
    if id:find("^rvf_") then
        for _, part in ipairs({ "_Title", "_F", "_s1_B", "_s1_O1", "_s1_O2", "_go_B", "_found_B", "_lost_B" }) do
            if not json:find('"UI_PRPGE_Story_' .. id .. part .. '"', 1, true) then missing[#missing + 1] = id .. part end
        end
    end
end
G.same(table.concat(missing, " "), "", "every mission mail has its texts")

-- server: a cache mission
local p = G.player({ username = "dana", x = 1000, y = 1000, profession = "rvf_nomad" })
G.players = { p }
p.getZ = function() return 0 end
local placesFound
package = package or {}
modules.PRPGE_TraderPlaces = {
    LIKES = {},
    Find = function(id, x, y, band) placesFound = modules.PRPGE_TraderPlaces.LIKES[id] return { x = 1600, y = 1000, z = 0, site = "garage", r = { x = 1598, y = 998, w = 4, h = 4 } } end,
    Town = function() return "" end,
    Reach = function() return true end,
}
local storyUpdates = {}
modules.PRPGE_MailServer = { Reply = function(_, command, args) if command == "StoryUpd" then storyUpdates[#storyUpdates + 1] = args.m end end }
storyServer.View = function(m) return { mid = m.mid, vars = { group = m.vars and m.vars.group } } end
local SV = require("RVFPDA_Server")
G.check(SV ~= nil and storyServer.HOOKS.rvf_pick ~= nil, "the server adds its hooks to the PDA's story server")
local m = storyServer.Start("dana", "rvf_toolbox")
G.same(m.vars.group, "the garage, 0.6 km east of where you stood", "the mail names the place")
G.check(placesFound and placesFound[1] == "garage", "the place is looked for among the mission's kind of buildings")
m.step, m.wait = "go", { to = "lost", at = 999 }
storyServer.HOOKS.rvf_arm("dana", m, "go")
G.check(#replies == 1 and replies[1].command == "Marks" and #replies[1].args.list == 1, "accepting sends a map mark")

local box = G.container()
box.isExplored = function() return true end
local shelf = { getContainerCount = function() return 1 end, getContainerByIndex = function() return box end }
G.land(function() return "open" end)
local plainSquare = G.square
G.square = function(x, y, z)
    local sq = plainSquare(x, y, z)
    sq.getObjects = function() return G.list(x == 1599 and y == 999 and { shelf } or {}) end
    return sq
end
function instanceof() return false end
G.server = true
function isMultiplayer() return true end
function sendServerCommand(_, module, command, args) replies[#replies + 1] = { module = module, command = command, args = args } end
p.x = 1570
SV.Missions()
G.same(#box.items, 2, "near the place the tools this game has go into its container (" .. box:types() .. ")")
G.same(#box.sent, 2, "and are sent to the players")
p.x = 1598
SV.Missions()
G.same(m.wait.to, "found", "reaching the room finds it")

local realFind = modules.PRPGE_TraderPlaces.Find
local spotFree = false
modules.PRPGE_TraderPlaces.Find = function() return nil end
modules.PRPGE_TraderPlaces.Reach = function() return spotFree end
local lone = storyServer.Start("dana", "rvf_toolbox")
G.same(lone.vars.group, "a place I will send once you answer", "with no place found the mail says one will follow")
lone.step, lone.wait = "go", { to = "lost", at = 999 }
storyServer.HOOKS.rvf_arm("dana", lone, "go")
SV.Missions()
G.same(lone.wait.to, "no", "still no place when accepted: the mission ends quietly, not as lost")
local again = storyServer.Start("dana", "rvf_toolbox")
again.step, again.wait = "go", { to = "lost", at = 999 }
spotFree = true
SV.Missions()
G.same(again.wait.to, "lost", "a place found when accepted keeps the mission going")
G.check(SV.Data().jobs.dana[tostring(again.mid)].armed, "and marks it on the map")
local placeName = SV.Data().jobs.dana[tostring(again.mid)].label
G.same(again.vars.group, placeName, "its mails now name the place")
G.check(#storyUpdates == 1 and storyUpdates[1].mid == again.mid and storyUpdates[1].vars.group == placeName, "and the PDA is sent the mission again, so the mails it shows read the place")
modules.PRPGE_TraderPlaces.Find = realFind
modules.PRPGE_TraderPlaces.Reach = function() return true end

-- server: career dispatch for a Nomad
RVFCareers = { professionKey = function(pl) return pl:getDescriptor():getCharacterProfession():getName() end }
SV.Careers()
G.check(storyServer.users.dana.started.rvf_nomad1 == 1, "a Nomad gets the campground mail")
G.check(not storyServer.users.dana.started.rvf_semi1, "but not the truck driver's")

-- client pages
G.client, G.server = true, false
modules["ISUI/ISPanel"] = true
local sent = {}
function sendClientCommand(_, module, command) sent[#sent + 1] = command end
function getTimestampMs() return G.clock or 0 end
function getText(key) return key end
ISPanel = { new = function(self, x, y, w, h) local o = { x = x, y = y, width = w, height = h } return setmetatable(o, self) end }
ISPanel.__index = ISPanel
function ISPanel:derive(name) local c = setmetatable({}, { __index = self }) c.__index = c c.Type = name return c end
function ISPanel:initialise() end
function ISPanel:addToUIManager() self.inUI = true end
function ISPanel:removeFromUIManager() self.inUI = false end
function ISPanel:setVisible(v) self.visible = v end
function ISPanel:isVisible() return self.visible end
function ISPanel:bringToTop() end
local drawn = {}
function ISPanel:drawText(s) drawn[#drawn + 1] = s end
function ISPanel:drawTextRight(s) drawn[#drawn + 1] = s end
function ISPanel:drawRect() end
function ISPanel:drawRectBorder() end
UIFont = { Small = 1, Medium = 2 }
ISWorldMap = { render = function() end, close = function() end }
RPGSkillTreeUI = { open = function() RPGSkillTreeUI.instance = { _pda = { phase = "ready" } } end }
HaloTextHelper = { addText = function() end }
p.getVehicle = function() return nil end
require("RVFPDA_Client")
require("RVFPDA_Pages")
G.same(#pda.DOCK, 2, "the two pages join the PDA's page list")

local menu = {}
local context = { addOption = function(_, text, _, fn) menu[#menu + 1] = { text = text, fn = fn } end }
G.fire("OnFillInventoryObjectContextMenu", 0, context, { G.item("Base.Axe") })
G.same(#menu, 0, "no menu on other items")
G.fire("OnFillInventoryObjectContextMenu", 0, context, { { items = { G.item("Base.PRPGE_SurvivorPDA") } } })
G.same(#menu, 2, "the PDA item offers Convoy and Crew board")
menu[1].fn()
G.fire("OnTick")
local page = pda.DOCK[1].get()
G.check(page and page.visible and RPGSkillTreeUI.instance, "Convoy opens the PDA and shows its page")
page._pdaDock = true
G.clock = 10000
page.x = 30
page:prerender()
G.same(sent[#sent], "Convoy", "the page asks the server for the convoy")
G.fire("OnServerCommand", "RVFPDA", "Convoy", { list = { { u = "dana", name = "Dana", x = 1000, y = 1000, health = 80 },
    { u = "sam", name = "Sam", x = 1300, y = 700, vehicle = "PickUpTruck", driver = true, speed = 52, fuel = .4 } } })
p.x, p.y = 1000, 1000
page:render()
local text = table.concat(drawn, "|")

G.check(text:find("Sam", 1, true) and text:find("km/h", 1, true) and text:find("NE", 1, true), "the convoy shows Sam driving, north-east of you")
page._pdaDock = nil
page:prerender()
G.check(not page.inUI and pda.DOCK[1].get() == nil, "closing the PDA closes the page")

G.finish()
