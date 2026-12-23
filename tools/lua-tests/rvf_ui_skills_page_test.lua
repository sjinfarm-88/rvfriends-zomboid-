local G = dofile("tools/lua-tests/game.lua")
next = nil
local UI_LUA = "mods/Interface/RVFUI/42/media/lua/client/"

local loaded = {}
function require(name)
    if loaded[name] or not name:find("^RVFUI/") then return end
    loaded[name] = true
    dofile(UI_LUA .. name .. ".lua")
end

local Base = {}
Base.__index = Base
function Base:derive(name)
    local class = setmetatable({}, self)
    class.__index, class.Type = class, name
    return class
end
function Base.new(class, x, y, w, h) return setmetatable({ x = x or 0, y = y or 0, width = w or 0, height = h or 0, visible = true }, class) end
function Base:getIsVisible() return self.visible end
function Base:getAbsoluteX() return self.x end
function Base:getAbsoluteY() return self.y end
function Base:setClearButton() end
function Base:setPlaceholderText(text) self.placeholder = text end
function Base:getInternalText() return self.text end
local mouse = { x = -10, y = -10 }
function Base:getMouseX() return mouse.x end
function Base:getMouseY() return mouse.y end
for _, name in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaled", "drawTextureScaledAspect", "setStencilRect", "clearStencilRect" }) do Base[name] = function() end end
local drawn = ""
function Base:drawText(text) drawn = drawn .. text .. "\n" end
Base.drawTextRight, Base.drawTextZoomed = Base.drawText, Base.drawText
ISUIElement, ISPanel, ISTextEntryBox = Base, Base, Base
function getTextManager() return { getFontHeight = function() return 16 end, MeasureStringX = function(_, _, text) return #text * 7 end } end
UIFont = { Small = 1, Medium = 2, Large = 3 }
function getCore() return { getScreenHeight = function() return 1080 end, getScreenWidth = function() return 1920 end } end
NinePatchTexture = { getSharedTexture = function() return nil end }
local texts = { IGUI_perks_Woodwork_Description = "Allows the building of wooden constructions.", IGUI_perks_Fitness_Description3 = "Climbs higher fences." }
function getTextOrNull(key) return texts[key] end
function getTexture() return nil end
Keyboard = setmetatable({}, { __index = function() return 1 end })
function isGamePaused() return false end

local STEPS = { 75, 150, 300, 750, 1500, 3000, 4500, 6000, 7500, 9000 }
local perks, perkList = {}, {}
Perks = { None = "None" }
local function category(id, name) return setmetatable({ getName = function() return name end }, { __tostring = function() return id end }) end
local function skill(id, name, parent, level, xp)
    local p = { level = level, xp = xp, getType = function() return id end, getName = function() return name end, getParent = function() return parent end,
        getXpForLevel = function(_, i) return STEPS[i] end }
    for i = 1, 10 do p["getXp" .. i] = function() return STEPS[i] end end
    perks[id], perkList[#perkList + 1] = p, p
end
local crafting, melee, physical = category("Crafting", "Crafting"), category("Combat", "Melee"), category("PhysicalCategory", "Physical")
skill("Woodwork", "Carpentry", crafting, 1, 75 + 60)
skill("Tailoring", "Tailoring", crafting, 0, 0)
skill("Cooking", "Cooking", crafting, 2, 225)
skill("Axe", "Axe", melee, 0, 10)
skill("Fitness", "Fitness", physical, 2, 225 + 30)
Perks.getMaxIndex = function() return #perkList end
Perks.fromIndex = function(i) return i end
PerkFactory = { getPerk = function(i) return perkList[i + 1] end }

local function asks(list) return function() return #list end, function(_, i)
    return { getPerk = function() return perks[list[i + 1][1]] end, getLevel = function() return list[i + 1][2] end }
end end
local function recipe(name, needs, learns, taught)
    local r = { getTranslationName = function() return name end, getName = function() return name end, needToBeLearn = function() return taught == true end }
    r.getRequiredSkillCount, r.getRequiredSkill = asks(needs)
    r.getAutoLearnAllSkillCount, r.getAutoLearnAllSkill = asks(learns)
    r.getAutoLearnAnySkillCount, r.getAutoLearnAnySkill = asks({})
    return r
end
local recipes = {
    recipe("Wooden Floor", { { "Woodwork", 1 } }, {}), recipe("Wooden Floor", { { "Woodwork", 2 } }, {}), recipe("Make Crate", { { "Woodwork", 2 } }, {}),
    recipe("Stag Trophy", { { "Woodwork", 2 } }, { { "Woodwork", 4 } }, true),
    recipe("Framepack", { { "Woodwork", 2 }, { "Tailoring", 3 } }, {}), recipe("Knit Hat", { { "Tailoring", 1 } }, {}),
}
recipes[#recipes + 1] = recipe("Garage Gate", { { "Cooking", 1 }, { "Tailoring", 5 } }, {})
recipes[#recipes + 1] = recipe("NCR_WoodenGateFrame", { { "Woodwork", 3 } }, {})
for i = 1, 40 do recipes[#recipes + 1] = recipe("Bookcase number " .. i, { { "Woodwork", 6 } }, {}) end
function getScriptManager()
    return { getAllCraftRecipes = function() return G.list(recipes) end, getAllBuildableRecipes = function() return G.list({}) end }
end

local books = {}
local player = { isDead = function() return false end, getPlayerNum = function() return 0 end, getPerkLevel = function(_, p) return p.level end,
    isRecipeKnown = function(_, r) return not r:needToBeLearn() end,
    getXp = function()
        return { getXP = function(_, p) return p.xp end, getMultiplier = function(_, id) return books[id] or 0 end, getPerkBoost = function() return 0 end }
    end }
function getSpecificPlayer() return player end
local clock = 1000
function getTimestampMs() return clock end

require "RVFUI/Skills"
local UI = RVFUI
local Skills, Road, Board = UI.Skills, UI.SkillRoad, UI.SkillsBoard
local box
local function open(w, h)
    local ui = Skills.Panel:new(0, 0, w, h, player)
    ui.rvf = { addControl = function(el) box = el end, placeControl = function(el, _, _, width) el.width = width end }
    ui:onShow()
    drawn = ""
    ui:render()
    G.same(UI.stopped[Board.WHAT], nil, "the page draws at " .. w .. " by " .. h)
    return ui
end
local function hit(ui, kind, match)
    for _, h in ipairs(ui.hits) do if h.kind == kind and (not match or match(h.data)) then return h end end
end
local function press(ui, h)
    ui:onMouseDown(h.x + 2, h.y + 2)
    ui:onMouseUp(h.x + 2, h.y + 2)
    drawn = ""
    ui:render()
end
local function says(text) return drawn:find(text, 1, true) ~= nil end

local ui = open(1800, 1000)
G.same(ui:board(), true, "the Skills page opens in the new look")
do
    local filled
    function ui:drawRect(x, y, w, h) if x == 0 and y == 0 and w == ui.width and h == ui.height then filled = (filled or 0) + 1 end end
    ui:prerender()
    G.same(filled, 1, "on a dark that is laid down before it")
    ui:render()
    G.same(filled, 1, "and never over it")
    ui.drawRect = nil
end
local tiles = 0
for _, h in ipairs(ui.hits) do if h.kind == "skill" and h.y > 100 then tiles = tiles + 1 end end
G.same(tiles, 5, "with a tile for every skill")
G.same(ui.selected, "Woodwork", "and one of them chosen")
G.same(says("Allows the building of wooden constructions."), true, "with the game's own words about it")
G.same(#hit(ui, "level").data.row.name > 0, true, "the levels ahead can be clicked")
G.same(hit(ui, "level", function(d) return d.level == 1 end), nil, "the ones reached cannot")

local levels = Road.levels(player, ui.view.row, "")
local function told(level)
    local out = {}
    for _, g in ipairs(level.groups) do out[#out + 1] = g.label .. " " .. table.concat(g.names, "+") end
    return table.concat(out, "; ")
end
G.same(told(levels[2]), "Make Crate; Better Wooden Floor; With its recipe Stag Trophy; With another skill Framepack (Tailoring 3)",
    "a level tells apart what is new, what is better, what needs its recipe and what needs another skill")
G.same(told(levels[4]), "Learned Stag Trophy", "and names what it teaches by itself")
G.same(levels[2].xp .. " " .. levels[3].xp, "90 390", "each level says how much XP is still to go")
perks.Tailoring.level = 3
G.same(told(Road.levels(player, ui.view.row, "")[2]), "Make Framepack+Crate; Better Wooden Floor; With its recipe Stag Trophy",
    "the other skill is not asked for once it is high enough")
perks.Tailoring.level = 0
G.same(Road.levels(player, { id = "Fitness", perk = perks.Fitness, level = 2 }, "")[3].said, "Climbs higher fences.", "a mod's own words about a level are shown")

local six = hit(ui, "level", function(d) return d.level == 6 end)
mouse.x, mouse.y = six.x + 60, six.y + 3
drawn = ""
ui:render()
G.same(says("click to make it your goal"), true, "pointing at a level with more than fits opens the whole list")
mouse.x, mouse.y = -10, -10
press(ui, six)
G.same(Skills.settings.goals.Woodwork, 6, "clicking a level makes it the goal")
G.same(says("your goal") and says("Carpentry 6"), true, "the level and the top of the page say so")
press(ui, hit(ui, "level", function(d) return d.level == 6 end))
G.same(Skills.settings.goals.Woodwork, nil, "clicking it again takes the goal away")

box.text = "knit"
box.onTextChange()
G.same(ui.selected, "Tailoring", "searching for a thing to make chooses the skill that makes it")
G.same(ui.view.found.Tailoring.level .. tostring(ui.view.found.Axe), "1nil", "and names the level")
box.text = "gate frame"
box.onTextChange()
G.same(ui.view.found.Woodwork and ui.view.found.Woodwork.name, "NCR Wooden Gate Frame", "a recipe a mod left with its code name reads like words")
box.text = "gate"
box.onTextChange()
G.same(ui.selected .. ui.view.found.Cooking.level, "Woodwork1", "a skill that makes it by itself goes before one that needs another skill too")
box.text = "axe"
box.onTextChange()
G.same(ui.selected, "Axe", "searching for a skill chooses it")
box.text = "zzz"
box.onTextChange()
drawn = ""
ui:render()
G.same(says("Nothing by that name"), true, "a search without a result says so")
box.text = ""
box.onTextChange()

press(ui, hit(ui, "show", function(d) return d == "begun" end))
G.same(#ui.view.cats .. " " .. #ui.view.cats[1].list, "3 2", "Begun leaves out skills without any XP")
press(ui, hit(ui, "show", function(d) return d == "pinned" end))
G.same(says("Nothing pinned yet"), true, "Pinned says how to pin while nothing is")
press(ui, hit(ui, "pin"))
G.same(#ui.view.cats, 1, "the Pin button pins the chosen skill")
press(ui, hit(ui, "show", function(d) return d == "all" end))

G.same(ui.view.strip[1][2] .. ui.view.strip[5][2], "Carpentry 24 of 5", "the top names the closest level and counts the skills begun")
books.Cooking = 3
ui:rebuild()
G.same(ui.view.strip[6][2], "Cooking x3", "and a skill book that is at work")
Skills.pace = function(id) return id == "Fitness" and 540 or nil end
ui:rebuild()
G.same(ui.view.strip[1][2] .. " " .. ui.view.strip[1][3], "Fitness 3 in 30 min", "a skill being learned right now comes first")

local goal, row = hit(ui, "goal"), ui.view.row
press(ui, goal)
local picker = hit(ui, "picker")
G.same(says("Which level is your goal?") and picker.y >= goal.y + goal.h, true, "Set a goal opens the levels under the button")
G.same(picker.x >= 0 and picker.x + picker.w <= ui.width, true, "inside the page")
press(ui, picker)
G.same(hit(ui, "picker") ~= nil, true, "a click beside the levels keeps it open")
local cell
for _, h in ipairs(ui.hits) do if h.kind == "level" and h.data.level == row.level + 2 then cell = h end end
press(ui, cell)
G.same(Skills.settings.goals[row.id], row.level + 2, "a click on a level sets the goal")
G.same(hit(ui, "picker"), nil, "and closes it")
Skills.setGoal(row.id, nil)
press(ui, hit(ui, "goal"))
press(ui, hit(ui, "goal"))
G.same(hit(ui, "picker"), nil, "the button closes it too")

press(ui, hit(ui, "look"))
G.same(tostring(ui:board()) .. tostring(says("RVF layout")), "falsetrue", "Plain layout brings the list back, with the way to return")
G.same(Skills.decode(Skills.encode(Skills.settings)).look, "plain", "and is remembered")
press(ui, hit(ui, "look"))
G.same(ui:board(), true, "RVF layout returns")

G.same(open(900, 500):board(), false, "a small window gets the plain list")
for i = 1, 60 do skill("Mod" .. i, "Skill " .. i, category("Mod" .. math.ceil(i / 3), "Mod " .. math.ceil(i / 3)), 0, 0) end
UI.XPFeed.list = nil
ui = open(1300, 760)
G.same(ui:board(), true, "a smaller window still gets the new look")
G.same(ui.bar ~= nil, true, "many more skills from mods scroll")
ui.scroll = 10000
ui:render()
for _, h in ipairs(ui.hits) do if h.kind == "skill" and h.y + h.h > ui.height + 0.5 then G.same(h.y, "inside", "no tile reaches past the page") end end
perks.Woodwork.level, perks.Woodwork.xp = 10, 40000
ui.selected = "Woodwork"
ui:rebuild()
drawn = ""
ui:render()
G.same(says("nothing left to learn") and hit(ui, "goal") == nil, true, "a skill at the top has no goal to set")
G.same(UI.stopped[Board.WHAT], nil, "nothing stopped along the way")

G.finish()
