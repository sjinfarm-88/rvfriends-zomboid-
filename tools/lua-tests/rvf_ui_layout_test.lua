local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Interface/RVFUI/42/media/lua/client/RVFUI/"

local function element(kind, x, y, w, h)
    local e = { Type = kind, x = x, y = y, width = w, height = h, visible = true }
    function e:getTable() return self end
    function e:getX() return self.x end
    function e:getY() return self.y end
    function e:getWidth() return self.width end
    function e:getHeight() return self.height end
    function e:setX(v) self.x = v end
    function e:setY(v) self.y = v end
    function e:isVisible() return self.visible end
    function e:setVisible(v) self.visible = v end
    function e:place() self.x, self.y = self.owner.settings.x, self.owner.settings.y end
    return e
end
local function at(e) return e.x .. "," .. e.y end

local files, stopped = {}, {}
RVFUI = { stopped = stopped, Settings = { addPage = function(page) G.page = page end }, Float = {
    readLines = function(name) return files[name] end,
    writeLines = function(name, lines) files[name] = lines end,
} }
function RVFUI.guard(what, fn, ...)
    if stopped[what] then return end
    local ok, err = pcall(fn, ...)
    if not ok then stopped[what] = err end
end
local function owner(x, y, w, h)
    local o = { settings = { x = x, y = y }, save = function() end }
    o.panel = element("Ours", x, y, w, h)
    o.panel.owner = o
    return o
end
RVFUI.MiniMap, RVFUI.XPFeed, RVFUI.HUD = owner(2227, 938, 300, 300), owner(6, 953, 320, 90), owner(2318, 491, 80, 300)
RVFUI.Theme = {}
local function stops()
    for what, err in pairs(stopped) do return what .. ": " .. tostring(err) end
    return "nil"
end

mhpHandle = element("ISMiniHealth", 2392, 76, 123, 240)
function mhpHandle:writeConfig() G.count("body saved") end
local card, prefs = element("PRPGE_PlayerCard", 700, 12, 300, 90), { x = 700, y = 12 }
local bar, version, speed, hotbar = element("EBAActionBar", 2215, 1280, 200, 30), element("WaterMarkUI", 0, 0, 100, 20), element("Speed", 1, 1, 1, 1), element("ISHotbar", 900, 1300, 400, 70)
EnteBA = { setOpt = function(k, v) EnteBA[k] = v end }
local playerCard = { card = card, Prefs = function() return prefs end, Save = function() G.count("card saved") end }
function require(name) return name == "PRPGE_PlayerCard" and playerCard or nil end
function getActivatedMods() return { contains = function(_, id) return id == "ProjectRPGExpanded" end } end
function getCore() return { getScreenWidth = function() return 2560 end, getScreenHeight = function() return 1440 end } end
function getPlayerHotbar() return hotbar end
function getTimestampMs() return G.ms or 0 end

local config, matrix = {}, { x = -30, y = 0, columns = 1, height = 64, horizontalDirection = "left", verticalDirection = "down", sortDirection = "columns", compactHiddenIndicators = true, hidden = false }
local rings, live = {}, {}
for _, name in ipairs({ "Bleeding", "Hunger", "Calorie", "Weight", "Thirst" }) do
    local id = "MS_" .. name .. "Indicator"
    config[id] = { hidden = false, autoHide = true, autoHideThreshold = 0, animationThreshold = 20 }
    rings[id] = element(id, 0, 0, 64, 64)
    rings[id].matrix = "matrix1"
    rings[id].loadConfig = function(self) self.hidden = config[id].hidden end
    live[#live + 1] = rings[id]
end
rings.MS_ThirstIndicator.matrix = nil
StatusWidget = { indicatorsByType = { [0] = rings } }
MSConfig = { beginBulkUpdate = function() end, endBulkUpdate = function() end,
    getIndicatorConfig = function(_, id) return config[id] end, updateIndicatorConfig = function(_, id, key, value) config[id][key] = value end,
    getMatrixConfig = function() return matrix end, updateMatrixConfigBatch = function(_, values) for k, v in pairs(values) do matrix[k] = v end end }
MS_MatrixManager = { getIndicatorMatrixId = function(ring) return ring.matrix end, setIndicatorMatrix = function(_, ring, id) ring.matrix = id end, refreshPlayer = function() G.count("rings placed") end }

local all = { mhpHandle, card, bar, version, speed, hotbar, element("Other", 5, 5, 5, 5) }
for _, ring in ipairs(live) do all[#all + 1] = ring end
UIManager = { getSpeedControls = function() return speed end, getUI = function() return { size = function() return #all end, get = function(_, i) return all[i + 1] end } end }

local function picture()
    local parts = { at(mhpHandle), at(card), at(bar), bar.anchorY or "-", at(RVFUI.MiniMap.panel), at(RVFUI.XPFeed.panel), at(RVFUI.HUD.panel), tostring(version.visible) }
    for _, ring in ipairs(live) do
        local c = config[ring.Type]
        parts[#parts + 1] = table.concat({ tostring(ring.matrix), tostring(c.hidden), tostring(c.autoHide), tostring(c.autoHideThreshold), tostring(ring.hidden or false) }, "/")
    end
    for _, key in ipairs({ "x", "y", "columns", "horizontalDirection", "verticalDirection", "sortDirection" }) do parts[#parts + 1] = tostring(matrix[key]) end
    return table.concat(parts, " ")
end

dofile(ROOT .. "ScreenLayout.lua")
local Layout = RVFUI.ScreenLayout
bar.anchorY = 1280
local before = picture()
G.fire("OnGameStart")
G.fire("OnTick")
G.same(picture(), before, "nothing moves until the layout is chosen")

local choice = G.page.sections[1].rows[1]
choice.set("corners")
G.same(stops(), "nil", "the Corners layout applies without an error")
G.same(at(mhpHandle) .. " " .. at(card), "28,1172 28,28", "body bottom left, PDA card top left")
G.same(at(RVFUI.MiniMap.panel) .. " " .. at(RVFUI.XPFeed.panel), "2232,1048 2212,128", "map bottom right above the weapon, XP under the clock")
G.same(matrix.x .. "," .. matrix.y .. " " .. matrix.columns, "171,1348 6", "the rings start beside the body and grow upwards")
G.same(tostring(config.MS_CalorieIndicator.hidden) .. " " .. tostring(rings.MS_WeightIndicator.hidden) .. " " .. tostring(rings.MS_HungerIndicator.hidden), "true true false", "the food rings leave, the hunger ring stays")
G.same(config.MS_HungerIndicator.autoHideThreshold .. " " .. config.MS_BleedingIndicator.autoHideThreshold, "20 0", "a ring waits for its own warning level, bleeding always shows")
G.same(tostring(version.visible) .. " " .. bar.anchorY .. " " .. EnteBA.barX, "false 10 2282", "the version line is away and the sorting tab saves its new place")
G.same(tostring(RVFUI.HUD.coveredBy("HUNGRY")) .. " " .. tostring(RVFUI.HUD.coveredBy("CANT_SPRINT")) .. " " .. tostring(RVFUI.HUD.coveredBy("BORED")), "true false false", "only a moodle whose ring is there leaves the moodle list")
G.same(RVFUI.HUD.foot.x .. "," .. RVFUI.HUD.foot.y, "28,1152", "the other moodles stand above the body")

mhpHandle:setX(500)
choice.set("corners")
G.same(at(mhpHandle), "28,1172", "choosing it again puts a dragged piece back in its corner")
RVFUI.HUD.leftFoot()
RVFUI.HUD.foot = nil
Layout.on, Layout.was = false, {}
version.visible = true
G.fire("OnGameStart")
G.fire("OnTick")
G.same(tostring(Layout.on) .. " " .. tostring(version.visible) .. " " .. tostring(RVFUI.HUD.foot) .. " " .. choice.get(), "true false nil corners", "the next start remembers it, hides the version line and leaves dragged moodles alone")
RVFUI.HUD.settings.x, RVFUI.HUD.settings.y = 90, 90
RVFUI.HUD.panel:place()
G.page.reset()
G.same(picture(), before, "putting every old place back restores all of it, ring links and settings included")
G.same(tostring(RVFUI.HUD.coveredBy) .. " " .. choice.get() .. " " .. files["RVFUI_layout.txt"][1], "nil own on=0", "and the moodles are whole again")
G.same(stops(), "nil", "without an error")

mhpHandle, StatusWidget, EnteBA = nil, nil, nil
playerCard = nil
function getActivatedMods() return { contains = function() return false end } end
all = { version }
choice.set("corners")
choice.set("own")
G.same(stops() .. " " .. at(RVFUI.MiniMap.panel), "nil 2227,938", "without the other HUD mods it moves only our own pieces, and back")

TwisTonFire_MHP = { handle = card }
all = { card, hotbar, speed, live[1], live[2], version }
hotbar.visible = false
dofile(ROOT .. "HubClear.lua")
local open = false
ViewpointUI = { Hub = { isOpen = function() return open end } }
G.fire("OnPreUIDraw")
G.same(tostring(card.visible) .. tostring(live[1].visible), "truetrue", "nothing is hidden while no screen is open")
open = true
G.fire("OnPreUIDraw")
G.same(tostring(card.visible) .. tostring(live[1].visible) .. tostring(speed.visible) .. tostring(version.visible), "falsefalsefalsetrue", "an open screen puts the pieces behind it away")
live[2].visible = true
G.fire("OnPreUIDraw")
G.same(live[2].visible, false, "also one that its own mod shows again")
G.same(RVFUI.HubClear.isPiece({}, { Type = "HydeCoUnderGround_MiningModeHUD" }), true, "the digging badge counts as a piece")
open = false
G.fire("OnPreUIDraw")
G.same(tostring(card.visible) .. tostring(live[1].visible) .. tostring(live[2].visible) .. tostring(speed.visible) .. tostring(hotbar.visible), "truetruetruetruefalse",
    "and they come back, except what was already hidden")

G.finish()
