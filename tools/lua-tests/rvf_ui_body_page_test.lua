local G = dofile("tools/lua-tests/game.lua")
next = nil
local UI_LUA = "mods/Interface/RVFUI/42/media/lua/client/"
local BODY_LUA = "mods/Body/RVFBody/42/media/lua/"

local loaded = {}
function require(name)
    if loaded[name] or not (name:find("^RVFUI/") or name:find("^RVFBody/")) then return end
    loaded[name] = true
    local path = (name:find("^RVFUI/") and UI_LUA or BODY_LUA .. "shared/") .. name .. ".lua"
    local file = io.open(path)
    if not file then return end
    file:close()
    dofile(path)
end

local Base = {}
Base.__index = Base
function Base:derive(name)
    local class = setmetatable({}, self)
    class.__index, class.Type = class, name
    return class
end
function Base.new(class, x, y, w, h) return setmetatable({ x = x or 0, y = y or 0, width = w or 0, height = h or 0, visible = true }, class) end
function Base:instantiate() self.javaObject = {} end
function Base:getIsVisible() return self.visible end
function Base:setVisible(v) self.visible = v end
function Base:addChild(child) child.parent = self end
function Base:getWidth() return self.width end
function Base:getHeight() return self.height end
function Base:setWidth(w) self.width = w end
function Base:setHeight(h) self.height = h end
function Base:getMouseX() return G.mouseX or -100 end
function Base:getMouseY() return G.mouseY or -100 end
function Base:getAbsoluteX() return self.x end
function Base:getAbsoluteY() return self.y end
local texts = {}
function Base:drawText(text) texts[#texts + 1] = text end
Base.drawTextRight, Base.drawTextZoomed = Base.drawText, Base.drawText
for _, name in ipairs({ "initialise", "setX", "setY", "drawRect", "drawRectBorder", "drawTextureScaled", "drawTextureScaledUniform", "drawTextureScaledAspect",
    "drawItemIcon", "drawLine2", "drawTextureAllPoint", "setStencilRect", "clearStencilRect" }) do Base[name] = function() end end
ISPanel, ISUIElement = Base:derive("ISPanel"), Base
UIFont, Keyboard = { Small = "S", Medium = "M", Large = "L" }, {}
function getTextManager() return { getFontHeight = function(_, font) return font == "S" and 16 or font == "M" and 23 or 26 end, MeasureStringX = function(_, _, text) return #text * 7 end } end
function getCore() return { getScreenWidth = function() return 2560 end, getScreenHeight = function() return 1440 end } end
function getTexture(path) return { path = path, getOffsetX = function() return 0 end, getOffsetY = function() return 0 end, getWidth = function() return 1 end, getHeight = function() return 1 end } end
function getActivatedMods() return { contains = function() return false end } end
local now, hours = 100000, 100
function getTimestampMs() return now end
function getGameTime() return { getWorldAgeHours = function() return hours end, getMinutesPerDay = function() return 90 end } end
function getText(id) return id end
function getItemNameFromFullType(fullType) return (fullType:gsub("^.*%.", "")) end
function instanceof() return false end
Perks = { Fitness = "Fitness", Strength = "Strength", Doctor = "Doctor" }
SandboxVars = { RVFBody = {} }
ISTimedActionQueue = { getTimedActionQueue = function() return { queue = {} } end }
CharacterStat = { HUNGER = "hunger", THIRST = "thirst" }

local NAMES = { "Hand_L", "Hand_R", "ForeArm_L", "ForeArm_R", "UpperArm_L", "UpperArm_R", "Torso_Upper", "Torso_Lower", "Head", "Neck", "Groin",
    "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R" }
BodyPartType = {}
local parts = {}
for i, name in ipairs(NAMES) do
    BodyPartType[name] = i - 1
    local part = {}
    part.bleeding = function() return part.bleeds == true end
    part.bandaged = function() return part.wrapped == true end
    part.isDeepWounded = function() return part.deep == true end
    part.getHealth = function() return part.health or 100 end
    part.getFractureTime = function() return 0 end
    parts[i] = part
end
local stats, bags = { hunger = 0, thirst = 0 }, {}
local bodyDamage = { getBodyParts = function() return G.list(parts) end, getBodyPart = function(_, i) return parts[i + 1] end }
local player = {
    getBodyDamage = function() return bodyDamage end,
    getStats = function() return { get = function(_, stat) return stats[stat] or 0 end } end,
    getInventory = function() return { getAllTypeRecurse = function() return G.list(bags) end } end,
    getUsername = function() return "me" end, getPerkLevel = function() return 5 end, getPlayerNum = function() return 0 end,
    hasTrait = function() return false end, isFemale = function() return true end, isDead = function() return false end,
}
G.players = { player }
local function bagOf(kind)
    return { getFullType = function() return "RVFBody.BloodBag" end, getModData = function() return { RVFBodyBloodType = kind } end, getDisplayName = function() return "Bag" end }
end

require "RVFUI/Core"
require "RVFUI/Theme"
local UI = RVFUI
local plainAt
UI.registerTab({ id = "body", title = "Body", order = 20, host = "health",
    create = function(_, x, y, w, h) plainAt = Base.new(ISPanel, x, y, w, h) return plainAt end, layout = function() end })
UI.registerTab({ id = "implants", title = "Implants", order = 25, host = "health", create = function(_, x, y, w, h) return Base.new(ISPanel, x, y, w, h) end })
require "RVFUI/PartPage"
require "RVFUI/Health"
require "RVFUI/BodyPage"
require "RVFUI/BodyBoard"
local Page, Board = UI.BodyPage, UI.BodyBoard
G.check(UI.byId.body.dressed and not UI.byId.implants.dressed, "only the Body page gets the new look")
G.same(tostring(Page.read(player)), "nil", "without RVF Body there is nothing to read")

require "RVFBody/Core"
require "RVFBody/Content"
local B, rec = RVFBody, nil
B.Client = { get = function() return rec end }
B.tocLimbs = function() return nil end

local server = io.open(BODY_LUA .. "server/RVFBody_Server.lua"):read("*a")
for name, ours in pairs({ BLEED_ML = Page.BLEED_ML, DEEP_BLEED_ML = Page.DEEP_BLEED_ML, REFILL_ML = Page.REFILL_ML, REFILL_MAX_NEED = Page.REFILL_MAX_NEED }) do
    G.same(ours, tonumber(server:match("local " .. name .. " = ([%d%.]+)")), name .. " is what RVF Body's server uses")
end
for _, share in ipairs({ Page.TIRES_BELOW, Page.SLEEPY_BELOW, Page.BLACKOUT_BELOW, Page.OFTEN_BELOW }) do
    G.check(server:find("pct < " .. share, 1, true) ~= nil, "something happens on the server below " .. share)
end
local organs = {}
for id in pairs(B.ORGANS) do organs[id] = true end
for _, id in ipairs(Page.ORGANS) do organs[id] = nil end
local left = 0
for _ in pairs(organs) do left = left + 1 end
G.same(left, 0, "every organ RVF Body can hurt has its picture and card")

local pageShown, wantsBoard = nil, true
local host = { board = function() return wantsBoard end, setPage = function(_, id) pageShown = id end }
local function open()
    local def = UI.byId.body
    local panel = def.create(player, 0, 0, 2430, 1330)
    panel.parent = host
    panel:instantiate()
    def.onShow(panel)
    return panel
end
local function drawn(panel)
    texts = {}
    panel:refresh()
    panel:render()
    return table.concat(texts, "\n")
end
local function press(panel, wanted)
    for _, h in ipairs(panel.hits) do
        if h.kind == "act" and wanted(h.data) then return panel:onMouseDown(h.x + 1, h.y + 1) end
    end
end
local function names(d)
    local out = {}
    for _, n in ipairs(Board.needs(d)) do out[#out + 1] = n.name end
    return table.concat(out, ", ")
end

local page = open()
drawn(page)
G.check(plainAt ~= nil and plainAt.visible, "while RVF Body has not answered yet, its own page shows")

rec = B.newRecord()
rec.blood = { ml = B.BLOOD_FULL, type = "A+" }
now = now + 60000
local written = drawn(page)
G.check(not plainAt.visible and written:find("Nothing. You are whole.", 1, true) ~= nil, "a healthy body needs nothing, and the plain page is put away")
G.check(written:find("How well each part of you works", 1, true) ~= nil, "with the overview below")
G.same(#Board.strip(Page.read(player)), 6, "six readings on top")

rec.blood.ml = 3300
rec.organs = { liver = 62, lungs = 24 }
rec.concussion = hours + 5.4
parts[15].bleeds, parts[15].deep, parts[3].bleeds = true, true, true
bags = { bagOf("B+"), bagOf("O-") }
local d = Page.read(player)
G.same(d.blood.perMinute, -12 * B.realTimeScale(), "a deep wound and a shallow one take 12 ml, on the server's clock")
G.same(names(d), "Bleeding, Low blood, Concussion, UI_rvfbody_slot_liver, bruised, UI_rvfbody_slot_lungs, bruised", "the most urgent comes first")
G.same(#d.blood.bags .. " " .. d.blood.bags[1].type .. " " .. d.blood.wrong, "1 O- 1", "a bag of the wrong type is counted, not offered")
parts[3].wrapped = true
G.same(Page.read(player).blood.perMinute, -8 * B.realTimeScale(), "a bandaged wound takes nothing")

now = now + 60000
written = drawn(page)
G.check(UI.stopped["page layout body"] == nil and written:find("you get sleepy too", 1, true) ~= nil and written:find("Bag of O-", 1, true) ~= nil, "the Body page draws with everything wrong at once")
press(page, function(data) return data.page end)
G.same(pageShown, "wounds", "Bleeding leads to the Wounds page")
local given
B.Client.queueSurgery = function(who, patient, bag, slot, mode) given = who == patient and slot .. " " .. mode .. " " .. bag:getModData().RVFBodyBloodType end
UI.Health.busy = function() return true end
press(page, function(data) return data.bag end)
G.same(tostring(given), "nil", "no transfusion while your hands are full")
UI.Health.busy = function() return false end
press(page, function(data) return data.bag end)
G.same(given, "blood transfuse O-", "Use gives you the bag that suits you")
for _, h in ipairs(page.hits) do
    if h.kind == "organ" and h.data == "liver" then page:onMouseDown(h.x + 1, h.y + 1) break end
end
G.same(page.state.organ, "liver", "a click on an organ keeps it lit")

parts[15].bleeds, parts[3].bleeds = false, false
stats.hunger = 0.7
d = Page.read(player)
G.same(d.blood.perMinute .. " " .. d.blood.held, "0 hungry", "no blood comes back while very hungry")
stats.hunger = 0
G.same(Page.read(player).blood.perMinute, Page.REFILL_ML, "and it does once fed")

rec = B.newRecord()
rec.blood = { ml = B.BLOOD_FULL, type = "O-" }
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "prototype", power = 88, cond = 90 }, eyes = { item = "RVFBody.OpticImplant", tier = "medical", power = 40, cond = 70, fault = "static" },
    lungs = { item = "RVFBody.RegenerativeGraft", settle = 35, cond = 100 }, ears = { item = "Gone.Mod", cond = 50 } }
B.tocLimbs = function()
    local limbs = {}
    for _, name in ipairs(B.TOC_LIMBS) do limbs[name] = {} end
    limbs.Hand_R = { cut = true }
    limbs.Foot_L = { cut = true, prosthesis = true }
    return limbs
end
d = Page.read(player)
G.same(names(d), "OpticImplant, UI_rvfbody_limb_Hand_R", "a faulty implant and a lost hand ask for help, a prosthesis does not")
now = now + 60000
page.height = 900
written = drawn(page)
G.check(UI.stopped["page layout body"] == nil and written:find("SyntheticHeart", 1, true) ~= nil and written:find("settling, 35%", 1, true) ~= nil, "implants show on their organs, in a low window too")
G.check(pcall(Board.strip, d) and d.others[#d.others] ~= nil, "an implant of a mod that is gone does no harm")

wantsBoard = false
drawn(page)
G.check(plainAt.visible, "Plain layout brings RVF Body's own page back")
wantsBoard = true
drawn(page)
G.check(not plainAt.visible, "and the new look puts it away again")

G.finish()
