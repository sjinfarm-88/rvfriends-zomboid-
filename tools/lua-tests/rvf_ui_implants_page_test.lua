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
local stats, items, tools, skill = { hunger = 0, thirst = 0 }, {}, {}, 5
local bodyDamage = { getBodyParts = function() return G.list(parts) end, getBodyPart = function(_, i) return parts[i + 1] end }
local player = {
    getBodyDamage = function() return bodyDamage end,
    getStats = function() return { get = function(_, stat) return stats[stat] or 0 end } end,
    getInventory = function()
        return {
            getAllTypeRecurse = function() return G.list({}) end,
            getFirstTypeRecurse = function(_, kind) return tools[kind] and { getCurrentUsesFloat = function() return tools[kind] end } or nil end,
            getAllEvalRecurse = function(_, wanted)
                local found = {}
                for _, item in ipairs(items) do if wanted(item) then found[#found + 1] = item end end
                return G.list(found)
            end,
        }
    end,
    getUsername = function() return "me" end, getPerkLevel = function() return skill end, getPlayerNum = function() return 0 end,
    hasTrait = function() return false end, isFemale = function() return true end, isDead = function() return false end,
}
G.players = { player }
local function implantItem(kind, tier, cond, fault)
    return { getFullType = function() return "RVFBody." .. kind end, getCondition = function() return cond or 100 end,
        getModData = function() return { RVFBodyTier = tier, RVFBodyFault = fault } end }
end
CharacterTrait = { get = function(id) return id end }
ResourceLocation = { of = function(id) return id end }
CharacterTraitDefinition = { getCharacterTraitDefinition = function(id)
    return { getLabel = function() return "trait " .. id end, getDescription = function() return "First line.<br>Second line." end, getTexture = function() return nil end }
end }

require "RVFUI/Core"
require "RVFUI/Theme"
local UI = RVFUI
local plainAt
UI.registerTab({ id = "implants", title = "Implants", order = 25, host = "health",
    create = function(_, x, y, w, h) plainAt = Base.new(ISPanel, x, y, w, h) return plainAt end, layout = function() end })
require "RVFUI/PartPage"
require "RVFUI/Health"
require "RVFUI/ImplantsPage"
require "RVFUI/ImplantsBoard"
local Page, Board = UI.ImplantsPage, UI.ImplantsBoard
G.check(UI.byId.implants.dressed, "the Implants page gets the new look")
G.same(tostring(Page.read(player)), "nil", "without RVF Body there is nothing to read")

require "RVFBody/Core"
require "RVFBody/Content"
local B, rec = RVFBody, nil
B.Client = { get = function() return rec end }
B.tocLimbs = function() return nil end

local server = io.open(BODY_LUA .. "server/RVFBody_Server.lua"):read("*a")
G.check(server:find("local gain = " .. Page.POWER_FROM_A_FULL_BATTERY .. " * battery:getCurrentUsesFloat()", 1, true) ~= nil, "a battery gives what RVF Body's server gives")
for item in pairs(B.implants) do
    local file = io.open("mods/Interface/RVFUI/42/media/ui/RVFUI/rvf_imp_" .. item:gsub("^.*%.", "") .. ".png")
    G.check(file ~= nil, item .. " has its own picture")
    if file then file:close() end
end

local host = { board = function() return true end, setPage = function() end }
local function open()
    local def = UI.byId.implants
    local panel = def.create(player, 0, 0, 2430, 1330)
    panel.parent = host
    panel:instantiate()
    def.onShow(panel)
    return panel
end
local function drawn(panel)
    now = now + 60000
    texts = {}
    panel:refresh()
    panel:render()
    panel:render()
    return table.concat(texts, "\n")
end
local function press(panel, kind)
    for _, h in ipairs(panel.hits) do
        if h.kind == "act" and h.data[kind] then return panel:onMouseDown(h.x + 1, h.y + 1) end
    end
end
local function slot(d, id)
    for _, s in ipairs(d.slots) do if s.id == id then return s end end
end
local function working() return UI.stopped["page layout implants"] == nil and UI.stopped["page implants"] == nil end

local page = open()
drawn(page)
G.check(plainAt ~= nil and plainAt.visible, "while RVF Body has not answered yet, its own page shows")

rec = B.newRecord()
local written = drawn(page)
G.check(working() and not plainAt.visible and written:find("Room for 20 more", 1, true) ~= nil, "a body without implants draws, and the plain page is put away")
G.check(written:find("3 implants fit here", 1, true) ~= nil and written:find("Human", 1, true) ~= nil, "every place says how much fits, and the bloodline shows")
G.same(#Board.strip(Page.read(player)), 6, "six readings on top")

items = { implantItem("RespiratorLungs", "medical"), implantItem("RespiratorLungs", "prototype") }
local d = Page.read(player)
G.same(slot(d, "lungs").carried.tier, "prototype", "of two of a kind the better one is offered")
G.same(tostring(slot(d, "lungs").carried.chance), "nil", "without tools there is no chance to show")
page.state.slot = "lungs"
G.check(drawn(page):find("needs surgery tools", 1, true) ~= nil, "and the page says what is missing")
tools = { Scalpel = 1, SutureNeedle = 1 }
written = drawn(page)
G.check(written:find("60% that it goes well", 1, true) ~= nil, "with tools the chance is RVF Body's own")
local did
B.Client.queueSurgery = function(who, patient, item, id, mode) did = (who == patient) and id .. " " .. mode .. " " .. (item and B.itemTier(item) or "") end
UI.Health.busy = function() return true end
drawn(page)
press(page, "install")
G.same(tostring(did), "nil", "no operation while your hands are full")
UI.Health.busy = function() return false end
drawn(page)
press(page, "install")
G.same(did, "lungs install prototype", "Install operates with the better one")

rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "prototype", power = 88, cond = 90 }, eyes = { item = "RVFBody.OpticImplant", tier = "medical", power = 20, cond = 70, fault = "leak" },
    skin = { item = "RVFBody.RegenerativeGraft", settle = 35, hrs = 25 }, spine = { item = "RVFBody.SpinalDampener", tier = "crude", power = 60, cond = 80, off = true },
    power = { item = "RVFBody.KineticCore", tier = "military", cond = 80 }, ears = { item = "Gone.Mod", cond = 50 } }
rec.organs = { liver = 30 }
page.state.slot = nil
did = nil
written = drawn(page)
d = Page.read(player)
G.check(working() and written:find("OpticImplant", 1, true) ~= nil, "implants in every state draw, one of a mod that is gone too")
G.check(written:find("UI_rvfbody_fault_leak", 1, true) ~= nil, "the faulty one is shown first")
G.same(slot(d, "eyes").has.drain, 2, "a leak drains twice as fast")
G.same(slot(d, "skin").has.settleHours, 47, "a graft counts down its hours")
local sum = 0
for _, p in ipairs(d.load.parts) do sum = sum + p.strain end
G.same(sum + d.load.limbs, d.load.used, "the strain of the parts adds up to RVF Body's total")
G.same(d.load.used, B.load(rec, nil), "which is its own number")

local called = {}
for _, name in ipairs({ "toggle", "repair", "charge", "reverie", "chooseBranch" }) do B.Client[name] = function(_, arg) called[#called + 1] = name .. " " .. tostring(arg) end end
page.state.slot = "heart"
drawn(page)
press(page, "remove")
G.same(tostring(did), "nil", "nothing is taken out at once")
press(page, "ask")
texts = {}
page:render()
page:render()
now = now + 200
press(page, "remove")
G.check(table.concat(texts, "\n"):find("Yes, take it out", 1, true) ~= nil and did == nil, "the first press only asks, and a double click is no answer")
now = now + 1000
press(page, "remove")
G.same(did, "heart remove ", "the second press takes it out")
now = now + 1000
page:render()
press(page, "ask")
page:render()
G.same(page.state.sure, "heart", "asked again")
G.check(not drawn(page):find("Yes, take it out", 1, true), "a question left alone is forgotten")
press(page, "ask")
page:onMouseDown(page.hits[1].x + 1, page.hits[1].y + 1)
G.same(tostring(page.state.sure), "nil", "looking at another place forgets the question")
page.state.slot = "heart"
drawn(page)
press(page, "repair")
press(page, "charge")
G.same(#called, 0, "no repair without a kit, no charge without a battery")
tools.Battery, tools[B.REPAIR_KIT_TYPE] = 0.5, 0.5
drawn(page)
for _, kind in ipairs({ "toggle", "repair", "charge" }) do press(page, kind) now = now + 1000 end
G.same(table.concat(called, ", "), "toggle heart, repair heart, charge nil", "the other buttons do what they say")

skill = 2
written = drawn(page)
G.check(written:find("Too much: stress", 1, true) ~= nil, "too much strain says what it does")
page.width, page.height = 1500, 880
drawn(page)
G.check(working(), "the page draws in a small window")
page.width, page.height = 2430, 1330

rec = B.newRecord()
rec.heritage, rec.genes = "halfelf", { level = 3, xp = 20 }
G.check(drawn(page):find("lineage_halfelf, level 3 of 5", 1, true) ~= nil and working(), "a half-elf has implants and a bloodline")
rec.heritage, rec.genes = "highelf", { level = 6, xp = 70 }
d = Page.read(player)
G.same(#Board.strip(d), 5, "an elf has five readings")
G.same(d.heritage.born[1].text, "First line.", "of a trait only the first line shows")
called = {}
written = drawn(page)
G.check(working() and written:find("What your blood gives you", 1, true) ~= nil, "an elf gets a page of their own")
press(page, "askPath")
G.same(#called, 0, "a path is for good, so the first press only asks")
now = now + 1000
page:render()
page:render()
press(page, "path")
now = now + 1000
press(page, "reverie")
G.same(table.concat(called, ", "), "chooseBranch loremaster, reverie nil", "then it is chosen, and Reverie starts")
rec.branch, rec.genes.level = "loremaster", 10
G.check(drawn(page):find("the highest level", 1, true) ~= nil and working(), "an elf at the highest level draws too")


rec = B.newRecord()
skill, page.state.slot = 5, "heart"
items = { implantItem("SyntheticHeart", "prototype", 4, "leak"), implantItem("SyntheticHeart", "military"), implantItem("SyntheticHeart", "military") }
d = Page.read(player)
G.same(slot(d, "heart").carried.tier .. " x" .. slot(d, "heart").carried.count, "military x2", "a sound implant is offered before a stronger one that is nearly dead")
written = drawn(page)
G.check(written:find("4% condition, UI_rvfbody_fault_leak", 1, true) ~= nil, "and the bad one says what is wrong with it")
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "crude", power = 60, cond = 100, fault = "static" } }
d = Page.read(player)
G.check(slot(d, "heart").better and drawn(page):find("you carry a better one", 1, true) ~= nil, "a better grade of the same implant is not hidden")
B.implants["RVFBody.SyntheticHeart"].replaces, B.ORGAN_LOSS = { pumping = 1 }, 0.6
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "military", power = 60, cond = 0 } }
d = Page.read(player)
G.same(slot(d, "heart").has.now .. " " .. tostring(slot(d, "heart").better), "40 true", "a worn-out heart leaves you the 40% of a missing one, so a sound one of the same grade is better")
written = drawn(page)
G.check(working() and written:find("Worn out, works at 40%", 1, true) ~= nil and written:find("repair it", 1, true) ~= nil and written:find("lasts under", 1, true) == nil, "and the page says so")
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "crude", power = 60, cond = 100, fault = "static" } }
local fullW, fullH = page.width, page.height
page.width, page.height = 1470, 855
G.check(drawn(page):find("You carry a better one: SyntheticHeart (UI_rvfbody_tier_military)", 1, true) ~= nil, "nor in a small window")
rec.slots = {}
page.state.slot = "eyes"
items = { implantItem("OpticImplant", "prototype"), implantItem("OpticImplant", "military"), implantItem("OpticImplant", "medical"), implantItem("OpticImplant", "crude"), implantItem("OpticImplant", "crude", 40), implantItem("OpticImplant", "medical", 30), implantItem("ThreatLens", "crude") }
written = drawn(page)
G.check(written:find("ThreatLens", 1, true) ~= nil and written:find(" in your bags. Show them", 1, true) ~= nil, "each kind you carry comes before further grades of one, and the rest is a click away")
press(page, "more")
written = drawn(page)
G.check(working() and written:find("Back to the first", 1, true) ~= nil and written:find("ThreatLens", 1, true) == nil, "the click shows the next ones")
page.width, page.height, page.state.slot = fullW, fullH, "heart"
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "crude", power = 60, cond = 100, fault = "static" } }
local readGifts, said = Page.gifts, "When your health falls very low it surges and heals you once per half charge. Can't stop an instant kill"
Page.gifts = function() return { said } end
items, rec.slots = { implantItem("SecondHeart", "medical", 60, "static"), implantItem("SecondHeart", "military") }, {}
for _, size in ipairs({ { 1470, 855 }, { 2430, 1330 } }) do
    page.width, page.height = size[1], size[2]
    written = string.gsub(drawn(page), "\n", " ")
    G.check(working() and written:find(said, 1, true) ~= nil, "what an implant does is written in full at " .. size[1])
end
Page.gifts = readGifts
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "crude", power = 60, cond = 100, fault = "static" }, skin = { item = "RVFBody.RegenerativeGraft", settle = 35, hours = 25, cond = 100 } }
written = drawn(page)
G.check(written:find("35% settled", 1, true) ~= nil and written:find("\n0%", 1, true) == nil, "a settling graft shows how far it is and no 0%")
skill = 2
G.same(tostring(slot(Page.read(player), "heart").has.canRepair), "false", "no kit is spent on a fault you can't clear")
G.check(drawn(page):find("Clearing the fault needs Electricity 4", 1, true) ~= nil, "and the page says so")

B.registerSlot("arm_l", { group = "limbs", part = "UpperArm_L", order = 20, limb = { cap = "manipulation", side = "L" } })
B.registerImplant("Other.Arm", { slot = "arm_l", limb = true, kind = "cyber", tier = "medical", load = 3 })
rec = B.newRecord()
G.check(slot(Page.read(player), "arm_l") == nil, "an arm of your own has no tile")
rec.gone = { arm_l = true }
page.state.slot = "arm_l"
items = { { getFullType = function() return "Other.Arm" end, getCondition = function() return 100 end, getModData = function() return {} end } }
local canInstall = B.canInstall
B.canInstall = function() return false, "still healing" end
written = drawn(page)
B.canInstall = canInstall
G.check(working() and written:find("Lost", 1, true) ~= nil and written:find("still healing", 1, true) ~= nil, "a lost one has, with what could take its place and why not yet")

B.Client.toggle = function() error("broken") end
rec.slots = { heart = { item = "RVFBody.SyntheticHeart", tier = "medical", power = 60, cond = 100 } }
page.state.slot = "heart"
drawn(page)
press(page, "toggle")
G.check(drawn(page):find("That did not work", 1, true) ~= nil, "a button that fails says so")
B.Client.toggle = function(_, arg) called = { arg } end
press(page, "toggle")
G.same(called[1], "heart", "and works again on the next press")

rec = B.newRecord()
rec.heritage, rec.genes = "woodelf", { level = 5, xp = 7 }
for _, size in ipairs({ { 1470, 740 }, { 1500, 765 }, { 2430, 1215 } }) do
    page.width, page.height = size[1], size[2]
    drawn(page)
    local offered = 0
    for _, h in ipairs(page.hits) do if h.kind == "act" and h.data.askPath and h.y + h.h <= size[2] then offered = offered + 1 end end
    G.same(offered, 2, "both paths can be chosen at " .. size[1])
end

G.finish()
