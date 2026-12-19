local G = dofile("tools/lua-tests/game.lua")
local ROOT = "installer/RVFCreator/42/media/lua/client/"

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFCreator/") then dofile(ROOT .. name .. ".lua") end
end

local Base = { Type = "Base" }
Base.__index = Base
function Base:derive(name)
    local cls = setmetatable({}, self)
    cls.__index = cls
    cls.Type = name
    return cls
end
function Base.new(cls, x, y, w, h)
    local o = setmetatable({}, cls)
    o.x, o.y, o.width, o.height, o.visible, o.children = x or 0, y or 0, w or 0, h or 0, true, {}
    return o
end
function Base:initialise() end
function Base:instantiate() self.javaObject = {}; if self.createChildren then self:createChildren() end end
function Base:addChild(c) c.parent = self; table.insert(self.children, c) end
function Base:removeChild(c)
    for i = #self.children, 1, -1 do if self.children[i] == c then table.remove(self.children, i) end end
end
for _, k in ipairs({ "X", "Y", "Width", "Height" }) do
    Base["set" .. k] = function(self, v) self[k == "X" and "x" or k == "Y" and "y" or k:lower()] = v end
    Base["get" .. k] = function(self) return self[k == "X" and "x" or k == "Y" and "y" or k:lower()] end
end
function Base:setVisible(v) self.visible = v end
function Base:getIsVisible() return self.visible end
function Base:getMouseX() return G.mouseX or 0 end
function Base:getMouseY() return G.mouseY or 0 end
function Base:bringToTop() end
function Base:setAnchorRight() end
function Base:setAnchorBottom() end
function Base:onResize() end
for _, f in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaledAspect", "setStencilRect", "clearStencilRect" }) do
    Base[f] = function() end
end
function Base:drawText(t) G.drawn = (G.drawn or "") .. "|" .. t end
Base.drawTextRight = Base.drawText
Base.drawTextCentre = Base.drawText
ISUIElement = Base
ISPanel = Base:derive("ISPanel")
ISPanelJoypad = Base:derive("ISPanelJoypad")
ISTextEntryBox = Base:derive("ISTextEntryBox")
function ISTextEntryBox.new(cls, text, x, y, w, h) local o = Base.new(cls, x, y, w, h); o.text = text; return o end
function ISTextEntryBox:setClearButton() end
function ISTextEntryBox:setText(t) self.text = t end
function ISTextEntryBox:getText() return self.text end
function ISTextEntryBox:getInternalText() return self.text end
ISUI3DModel = Base:derive("ISUI3DModel")
for _, f in ipairs({ "setState", "setIsometric", "setDoRandomExtAnimations", "setZoom", "setYOffset" }) do ISUI3DModel[f] = function() end end
function ISUI3DModel:setDirection(d) self.dir = d end
function ISUI3DModel:getDirection() return self.dir end
function ISUI3DModel:setSurvivorDesc(d) G.count("avatar") end
local function dir(n) return { n = n, RotLeft = function(s) return dir(s.n + 1) end, RotRight = function(s) return dir(s.n - 1) end } end
IsoDirections = { S = dir(0) }

UIFont = { Small = "S", Medium = "M", Large = "L" }
Keyboard = { KEY_ESCAPE = 1 }
function getTextManager() return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
function getTimestampMs() return 1000 end
function getTextOrNull() return nil end
function getSoundManager() return { playUISound = function() end } end
local optionValue = true
PZAPI = { ModOptions = {
    create = function() return { addTickBox = function() end } end,
    getOptions = function() return { getOption = function() return { getValue = function() return optionValue end } end } end,
} }

local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end

local traits, byType = {}, {}
local function trait(id, cost, opts)
    opts = opts or {}
    local def = { id = id, type = { id = id }, cost = cost, free = opts.free or false, excl = opts.excl or {}, granted = opts.granted or {}, mpOff = opts.mpOff }
    function def:getType() return self.type end
    function def:getLabel() return self.id end
    function def:getCost() return self.cost end
    function def:isFree() return self.free end
    function def:getDescription() return self.id .. " desc" end
    function def:getTexture() return nil end
    function def:isDisabledInMultiplayer() return self.mpOff == true end
    function def:isMutuallyExclusive(o) for _, x in ipairs(self.excl) do if x == o.id then return true end end return false end
    function def:getGrantedTraits()
        local out = {}
        for _, g in ipairs(self.granted) do out[#out + 1] = byType[g].type end
        return list(out)
    end
    traits[#traits + 1] = def
    byType[id] = def
    return def
end
trait("keenhearing", 6, { excl = { "deaf", "rvfbody:highelf", "rvfbody:woodelf" } })
trait("deaf", -12, { excl = { "keenhearing" } })
trait("strong", 10)
trait("smoker", -2)
trait("nightowl", 2, { mpOff = true })
trait("nightvision", 0, { free = true })
trait("rvfbody:highelf", 7, { excl = { "keenhearing", "rvfbody:woodelf" }, granted = { "nightvision" } })
trait("rvfbody:woodelf", 6, { excl = { "keenhearing", "rvfbody:highelf" }, granted = { "nightvision" } })
local function typeDef(t) for _, d in ipairs(traits) do if d.type == t then return d end end end

CharacterTraitDefinition = {
    getTraits = function() return list(traits) end,
    getCharacterTraitDefinition = function(t) return typeDef(t) end,
}
local function prof(id, cost)
    local p = { id = id, type = { id = id } }
    function p:getType() return self.type end
    function p:getUIName() return self.id end
    function p:getCost() return cost end
    function p:getDescription() return id .. " job" end
    function p:getTexture() return nil end
    return p
end
CharacterProfession = { UNEMPLOYED = nil }
local profs = { prof("unemployed", 8), prof("nomad", 2), prof("doctor", -2) }
CharacterProfession.UNEMPLOYED = profs[1].type
CharacterProfessionDefinition = { getProfessions = function() return list(profs) end }

RVFBody = {
    trait = function(id) return byType[id].type end,
    lineages = function()
        return {
            { id = "human", cost = 0, implants = true, nameKey = "UI_rvfbody_lineage_human" },
            { id = "highelf", trait = "rvfbody:highelf", cost = 7, implants = false, paths = { "loremaster" }, nameKey = "UI_rvfbody_lineage_highelf", bornKey = "b", drawbackKey = "d" },
            { id = "woodelf", trait = "rvfbody:woodelf", cost = 6, implants = false, paths = {}, nameKey = "UI_rvfbody_lineage_woodelf" },
        }
    end,
}

local desc = { female = false, first = "Ash", last = "Rowe", hair = "Short", beard = "" }
local hv = { skin = 0, bodyHair = -1, visuals = {} }
function hv:getSkinTextureIndex() return self.skin end
function hv:getHairModel() return desc.hair end
function hv:getBeardModel() return desc.beard end
function hv:setHairModel(id) desc.hair = id end
function hv:setBeardModel(id) desc.beard = id end
function hv:getHairColor() return { getRedFloat = function() return 0.1 end, getGreenFloat = function() return 0.1 end, getBlueFloat = function() return 0.1 end } end
function hv:getBodyHairIndex() return self.bodyHair end
function hv:hasBodyVisualFromItemType(t) return self.visuals[t] == true end
function desc:getHumanVisual() return hv end
function desc:isFemale() return self.female end
function desc:setForename(v) self.first = v end
function desc:setSurname(v) self.last = v end
function desc:getForename() return self.first end
function desc:getSurname() return self.last end
function desc:getCommonHairColor()
    return list({ { getRedFloat = function() return 0.2 end, getGreenFloat = function() return 0.1 end, getBlueFloat = function() return 0.05 end } })
end

local function combo(opts)
    local c = { options = {}, selected = 1 }
    for _, o in ipairs(opts) do c.options[#c.options + 1] = { text = o[1], data = o[2] } end
    function c:getOptionData(i) return self.options[i] and self.options[i].data end
    return c
end
local main = setmetatable({ visible = false }, { __index = ISPanelJoypad })
main.forenameEntry = ISTextEntryBox:new("Ash", 0, 0, 1, 1)
main.surnameEntry = ISTextEntryBox:new("Rowe", 0, 0, 1, 1)
main.genderCombo = combo({ { "F" }, { "M" } })
main.voiceTypeCombo = combo({ { "Voice A", "a" }, { "Voice B", "b" } })
main.voicePitchSlider = { v = 0, setCurrentValue = function(s, v) s.v = v end, getCurrentValue = function(s) return s.v end }
main.hairTypeCombo = combo({ { "Bald", "" }, { "Short", "Short" }, { "Long", "Long" } })
main.skinColors = { { r = 1, g = 0.9, b = 0.7 }, { r = 0.5, g = 0.4, b = 0.3 } }
main.colorPickerSkin = {}
function main:setVisible(v) G.count("mainSetVisible" .. tostring(v)); self.visible = v end
function main:onGenderSelected(c) desc.female = c.selected == 1; G.count("gender") end
function main:onHairTypeSelected(c) desc.hair = c:getOptionData(c.selected) end
function main:onSkinColorPicked() hv.skin = self.colorPickerSkin.index - 1 end
function main:onHairColorPicked(c) G.hairColor = c end
function main:onVoiceTypeSelected() G.count("voice") end
function main:onRandomCharacter() G.count("random") end
function main:onOptionMouseDown(b) G.count("main" .. b.internal) end

local pr = setmetatable({ visible = false, pointToSpend = 0, cost = 0, freeTraits = {} }, { __index = ISPanelJoypad })
pr.listboxTraitSelected = { items = {} }
pr.listboxProf = { items = {} }
function pr:isTraitEnabled() return true end
function pr:PointToSpend() return self.pointToSpend + self.cost + 4 end
function pr:checkXPBoost() end
function pr:addTrait(def)
    self.pointToSpend = self.pointToSpend - def:getCost()
    table.insert(self.listboxTraitSelected.items, { item = def })
    for _, g in ipairs(def.granted) do table.insert(self.listboxTraitSelected.items, { item = byType[g] }) end
end
function pr:removeTrait(i)
    local def = self.listboxTraitSelected.items[i].item
    table.remove(self.listboxTraitSelected.items, i)
    self.pointToSpend = self.pointToSpend + def:getCost()
    for _, g in ipairs(def.granted) do
        for j = #self.listboxTraitSelected.items, 1, -1 do
            if self.listboxTraitSelected.items[j].item.id == g then table.remove(self.listboxTraitSelected.items, j) end
        end
    end
end
function pr:onSelectProf(p) self.profession = p; self.cost = p:getCost() end
function pr:onOptionMouseDown(b) G.count("prof" .. b.internal) end

CharacterCreationProfession = {}
function CharacterCreationProfession.setVisible(self, v) G.count("vanillaShown" .. tostring(v)); self.visible = v end
ISPanelJoypad.setVisible = function(self, v) self.visible = v end

MainScreen = { instance = ISPanel:new(0, 0, 1920, 1080) }
MainScreen.instance.charCreationMain = main
MainScreen.instance.charCreationProfession = pr
MainScreen.instance.desc = desc
function getAllHairStyles() return list({ "", "Short", "Long" }) end
function getAllBeardStyles() return list({ "", "Full" }) end
function getHairStylesInstance()
    local style = { isNoChoose = function() return false end }
    return { FindFemaleStyle = function() return style end, FindMaleStyle = function() return style end }
end
SurvivorFactory = { randomName = function(d) d.first, d.last = "Sam", "Lee" end }

dofile(ROOT .. "RVFCreator/Core.lua")
dofile(ROOT .. "RVFCreator/Draw.lua")
dofile(ROOT .. "RVFCreator/Model.lua")
dofile(ROOT .. "RVFCreator/Sections.lua")
dofile(ROOT .. "RVFCreator/Screen.lua")
G.fire("OnGameBoot")
local C, M = RVFCreator, RVFCreator.Model
pr:onSelectProf(profs[1])

CharacterCreationProfession.setVisible(pr, true, nil)
local S = C.Screen.instance
G.check(S ~= nil, "opening the job screen opens RVF Creator instead")
G.check(pr.visible == false, "the game's job screen stays hidden underneath")
G.same(G.calls["mainSetVisibletrue"], 1, "the game's look screen is prepared once (outfit, Spongie's refresh)")
G.check(main.visible == false, "the game's look screen stays hidden too")
G.check(S.parent == MainScreen.instance, "RVF Creator sits on the main screen")

S:close()
CharacterCreationProfession.setVisible(pr, true, { joypad = 1 })
G.check(C.Screen.instance == nil and pr.visible == true, "a controller player gets the game's screens")
optionValue = false
CharacterCreationProfession.setVisible(pr, true, nil)
G.check(C.Screen.instance == nil, "with the option off the game's screens show")
optionValue = true
local other = setmetatable({}, { __index = ISPanelJoypad })
CharacterCreationProfession.setVisible(other, true, nil)
G.check(C.Screen.instance == nil, "split-screen co-op creation is left alone")

CharacterCreationProfession.setVisible(pr, true, nil)
S = C.Screen.instance

local list = M.heritages()
G.same(#list, 3, "heritages come from RVFBody.lineages")
G.same(M.heritage().id, "human", "a new character starts human")
M.setHeritage(list[3])
G.same(M.heritage().id, "woodelf", "picking Wood elf adds its trait")
G.check(M.hasTrait(byType["nightvision"]), "the lineage's gifts come with it")
M.setHeritage(list[2])
G.same(M.heritage().id, "highelf", "switching lineage swaps the trait")
G.check(not M.hasTrait(byType["rvfbody:woodelf"]), "the old lineage is gone")
G.same(M.points(), 4 + 8 - 7, "points follow the lineage cost")
M.setHeritage(list[1])
G.same(#M.selectedTraits(), 0, "human takes the lineage away again")

M.addTrait(byType["keenhearing"])
local ok = M.setHeritage(list[3])
G.check(ok and not M.hasTrait(byType["keenhearing"]), "picking an elf swaps out a clashing trait the player chose")

local good = M.traits(true)
local names = {}
for _, t in ipairs(good) do names[#names + 1] = t.def.id end
G.check(not table.concat(names, ","):find("rvfbody"), "lineage traits stay out of the trait lists")
G.check(table.concat(names, ","):find("nightowl") ~= nil, "single player shows every trait")
G.client = true
names = {}
for _, t in ipairs(M.traits(true)) do names[#names + 1] = t.def.id end
G.check(table.concat(names, ","):find("nightowl") == nil, "multiplayer hides traits disabled there")
G.client = false
G.same(M.traits(false, "smo")[1].def.id, "smoker", "trait search")

M.addTrait(byType["strong"])
G.check(M.points() < 0 and not M.canPlay(), "over budget blocks Play")
S:play()
G.same(G.calls["mainNEXT"], nil, "Play does nothing while over budget")
M.removeTrait(byType["strong"])

M.setProfession(profs[2])
G.same(pr.profession, profs[2], "the job goes through the game's own selector")
local jobs = M.professions()
G.same(jobs[1], profs[1], "Unemployed is listed first")

M.setFemale(true)
G.check(desc.female and G.calls.gender == 1, "gender goes through the game's handler")
M.setFemale(true)
G.same(G.calls.gender, 1, "picking the same gender twice does nothing")
M.setHair("Long")
G.same(desc.hair, "Long", "hair goes through the game's combo")
main.hairTypeCombo = nil
M.setHair("Short")
G.same(desc.hair, "Short", "hair is set directly when another mod took the combo away")
M.setSkin(2)
G.same(hv.skin, 1, "skin tone goes through the game's picker")
M.setVoice(2, 30)
G.check(main.voiceTypeCombo.selected == 2 and main.voicePitchSlider.v == 30, "voice and pitch are set on the game's controls")

for _, section in ipairs(C.Sections.list) do
    S:select(section)
    local okDraw, err = pcall(function() S:prerender(); S:render() end)
    G.check(okDraw, "section " .. section.id .. " draws" .. (okDraw and "" or (": " .. tostring(err))))
    G.check(#S.rows > 0, "section " .. section.id .. " has rows")
end

S:select(C.Sections.list[1])
local lx, ly = S:listArea()
local before = M.heritage().id
G.mouseX, G.mouseY = lx + 5, ly + 5
S:onMouseDown(lx + 5, ly + 5)
G.same(M.heritage().id, "human", "clicking the first card picks Human (was " .. before .. ")")

S.firstBox:setText("Robin")
S:play()
G.same(desc.first, "Robin", "the typed name reaches the character")
G.same(G.calls["mainNEXT"], 1, "Play runs the game's own start once")
G.check(C.Screen.instance == nil, "RVF Creator closes on Play")

CharacterCreationProfession.setVisible(pr, true, nil)
C.Screen.instance:back()
G.same(G.calls["profBACK"], 1, "Back goes through the game's own back button")

G.same(G.logged("[RVFCreator]"), 0, "nothing failed inside the screen")
G.finish()
