local G = dofile("tools/lua-tests/game.lua")
next = nil
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end

local LUA = "mods/Body/RVFBody/42/media/lua/"
local WHERE = { ["RVFBody/Core"] = "shared/", ["RVFBody/Content"] = "shared/", ["RVFBody/Grades"] = "shared/", ["RVFBody/Hooks"] = "shared/", ["RVFBody/Animals"] = "shared/", RVFBody_Client = "client/", RVFBody_Moodles = "client/" }
local loaded = {}
function require(name)
    if name:find("^TOC/") then error("no module " .. name) end
    if WHERE[name] and loaded[name] == nil then loaded[name] = dofile(LUA .. WHERE[name] .. name .. ".lua") or true end
    return loaded[name]
end

local Element = {}
Element.__index = Element
function Element:derive()
    local class = setmetatable({}, { __index = self })
    class.__index = class
    return class
end
function Element:new(x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, self) end
for _, name in ipairs({ "initialise", "instantiate", "addChild", "setVisible", "drawRect", "drawRectBorder", "drawTextureScaled",
    "setStencilRect", "clearStencilRect", "setX", "setY" }) do Element[name] = function() end end
function Element:setWidth(w) self.width = w end
function Element:setHeight(h) self.height = h end
function Element:drawText(text, _, y) self.texts[#self.texts + 1] = { text = text, y = y } end
ISPanel, ISUIElement, ISCollapsableWindow = Element:derive(), Element:derive(), Element:derive()
RVFBodyFigure = ISPanel:derive()

UIFont, Keyboard = { Small = 1, Medium = 2 }, {}
function getTextManager()
    return { getFontHeight = function(_, font) return font == 2 and 22 or 16 end, MeasureStringX = function(_, _, text) return #text * 7 end }
end
function getScriptManager() return { FindItem = function() return nil end } end
function getItemNameFromFullType(fullType) return fullType end
function getText(id) return id end
function instanceof() return false end
local hours = 100
function getGameTime() return { getWorldAgeHours = function() return hours end } end
function getTimestampMs() return hours * 1000 end
Perks = { Fitness = "Fitness", Strength = "Strength" }
SandboxVars = { RVFBody = {} }
ModData.get = function(key) return G.modData[key] end

BodyPartType = setmetatable({}, { __index = function(_, name) return name end })
local part = { getHealth = function() return 100 end, getFractureTime = function() return 0 end }
local player = {
    getBodyDamage = function() return { getBodyPart = function() return part end } end,
    getUsername = function() return "trevor" end, getPerkLevel = function() return 5 end, getPlayerNum = function() return 0 end,
    getInventory = function() return { getFirstTypeRecurse = function() end, containsTypeRecurse = function() return false end } end,
}
G.players = { player }
function getPlayer() return player end

dofile("mods/Interface/RVFUI/42/media/lua/client/RVFUI/Core.lua")
RVFUI.registerTab({ id = "health", title = "Health", create = function() end })
require "RVFBody_Client"
require "RVFBody_Moodles"
dofile(LUA .. "client/RVFBody_Tabs.lua")
local B = RVFBody

G.check(B.Moodles.levels ~= nil and #G.events.EveryOneMinute == 1, "without Moodle Framework the levels still work and no moodle is updated")
local pages = {}
for _, def in ipairs(RVFUI.pagesOf("health")) do pages[#pages + 1] = def.id end
G.same(table.concat(pages, " "), "body implants", "Body and Implants are pages of the Health tab")
G.same(RVFUI.byId.body.host, "health", "the page names Health as its host itself")

local rec = B.newRecord()
G.modData[B.key("trevor")] = rec
local function drawn(id, host, scroll)
    local panel = RVFUI.byId[id].create(player, 0, 0, 900, 700)
    panel.texts, panel.scroll = {}, scroll or 0
    panel.rvf = host and { host = host }
    panel:render()
    return panel.texts
end
for id, title in pairs({ body = "UI_rvfbody_tabBody", implants = "UI_rvfbody_tabImplants" }) do
    local alone, page = drawn(id), drawn(id, "page")
    G.check(alone[1].text == title and alone[1].y == 12, id .. ": its own tab or window starts with its title")
    G.check(page[1].text == alone[2].text and #page == #alone - 1, id .. ": as a page the title goes and the rest stays")
    G.same(alone[2].y - page[1].y, id == "body" and 0 or 32, id .. ": as a page the space of the title goes too")
end
G.same(drawn("body", nil, 40)[1].y, 12, "the body title stays put while the list scrolls")
G.same(drawn("implants", nil, 40)[1].y, -28, "the implants title scrolls with its list")

RVFUI.Theme = { font = function() return UIFont.Small end, titleFont = function() return UIFont.Medium end, fontShift = function() return UIFont.Medium end }
local function sized(id, w, h, heritage)
    rec.heritage, rec.genes = heritage, heritage and { level = 2, xp = 7 } or nil
    local panel = RVFUI.byId[id].create(player, 0, 0, w, h)
    panel.texts, panel.rvf = {}, { host = "page" }
    panel:render()
    return panel
end
local roomy, tight = sized("implants", 1600, 900, "highelf"), sized("implants", 1600, 200, "highelf")
G.check(roomy.larger and not tight.larger, "the text grows one step where the whole page still fits")
G.check(not sized("implants", 1600, 900).larger, "a long page keeps the normal size")
local seen = {}
for _, line in ipairs(roomy.texts) do seen[line.text] = (seen[line.text] or 0) + 1 end
G.check(seen["10"] == 1 and seen.UI_rvfbody_pathStep == 1 and not seen.UI_rvfbody_installedHead, "elves see their ten levels once and no list of implants")
rec.heritage, rec.genes, RVFUI.Theme = nil, nil, nil

local function badge(id) return RVFUI.byId[id].badge(player) end
G.check(not badge("body") and not badge("implants"), "a healthy body shows no dot")
rec.organs.liver = 12
G.same(badge("body"), true, "a bruised organ: amber dot")
rec.concussion = hours + 9
G.same(badge("body"), "bad", "a fresh concussion: red dot")
rec.organs, rec.concussion = {}, nil
rec.blood = { ml = B.BLOOD_FULL * 0.5, type = "O+" }
G.same(badge("body"), "bad", "half the blood gone: red dot")
rec.blood.ml = B.BLOOD_FULL
rec.slots.heart = { item = "RVFBody.SyntheticHeart", cond = 100, power = 80, tier = "medical", q = 1 }
G.check(not badge("implants") and not badge("body"), "a charged implant in good order: no dot")
rec.slots.heart.power = 15
G.same(badge("implants"), true, "low power: amber dot")
rec.slots.heart.power = 0
G.same(badge("implants"), "bad", "no power: red dot")
rec.slots.heart.off = true
G.check(not badge("implants"), "switched off on purpose: no dot")
rec.slots.heart = { item = "RVFBody.SyntheticHeart", cond = 100, power = 80, tier = "medical", q = 1, fault = "leak" }
G.same(badge("implants"), "bad", "a fault: red dot")
rec.slots = { heart = { item = "RVFBody.RegenerativeGraft", cond = 100, settle = 40, tier = "medical", q = 1 } }
G.same(badge("implants"), true, "a graft that is settling without medicine: amber dot")
rec.antiRej = hours + 10
G.check(not badge("implants"), "settling with anti-rejection medicine: no dot")
G.modData[B.key("trevor")] = nil
G.check(not badge("body") and not badge("implants"), "no record yet: no dot and no error")

local opened = {}
B.UI.open = function() opened[#opened + 1] = "own window" end
B.Client.open(player)
RVFUI.openTab = function(id) opened[#opened + 1] = "Health page " .. id end
B.Client.open(player)
RVFUI = nil
B.Client.open(player)
G.same(table.concat(opened, ", "), "own window, Health page body, own window", "the right-click entry opens the page, or our own window without RVF UI")
G.finish()
