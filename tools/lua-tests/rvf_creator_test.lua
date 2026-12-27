local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Body/RVFCreator/42/media/lua/client/"
local SHARED = "mods/Body/RVFCreator/42/media/lua/shared/"
local SERVER = "mods/Body/RVFCreator/42/media/lua/server/"
function table.isempty(t) for _ in pairs(t) do return false end return true end

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFCreator/") then
        local f = io.open(ROOT .. name .. ".lua")
        if f then f:close(); dofile(ROOT .. name .. ".lua") else dofile(SHARED .. name .. ".lua") end
    end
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
function Base:addChild(c) if not c.javaObject then c:instantiate() end c.parent = self; table.insert(self.children, c) end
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
for _, f in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaledAspect", "drawTextureScaled", "drawTextureScaledUniform", "setStencilRect", "clearStencilRect" }) do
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
function ISTextEntryBox:setPlaceholderText(t) self.hint = t end
function ISTextEntryBox:setText(t) self.text = t end
function ISTextEntryBox:isFocused() return false end
function ISTextEntryBox:getText() return self.text end
function ISTextEntryBox:getInternalText() return self.text end
ISUI3DModel = Base:derive("ISUI3DModel")
local function needsJava(self) if not self.javaObject then error("attempted index: setState of non-table: null") end end
for _, f in ipairs({ "setState", "setIsometric", "setDoRandomExtAnimations", "setZoom", "setYOffset" }) do ISUI3DModel[f] = needsJava end
function ISUI3DModel:setDirection(d) needsJava(self); self.dir = d end
function ISUI3DModel:getDirection() return self.dir end
function ISUI3DModel:reportEvent(e) self.events = self.events or {}; table.insert(self.events, e) end
function ISUI3DModel:setVariable(k, v) self.vars = self.vars or {}; self.vars[k] = v end
function ISUI3DModel:setSurvivorDesc(d) G.count("avatar") end
local function dir(n) return { n = n, RotLeft = function(s) return dir(s.n + 1) end, RotRight = function(s) return dir(s.n - 1) end } end
IsoDirections = { S = dir(0) }

UIFont = { Small = "S", Medium = "M", Large = "L" }
Keyboard = { KEY_ESCAPE = 1, KEY_Z = 44, KEY_Y = 21 }
local clip = ""
Clipboard = { setClipboard = function(t) clip = t end, getClipboard = function() return clip end }
local ctrlDown, shiftDown = false, false
function isCtrlKeyDown() return ctrlDown end
function isShiftKeyDown() return shiftDown end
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
    local p = { id = id, type = setmetatable({ id = id }, { __tostring = function() return "base:" .. id end }) }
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
local pieces = {}
function hv:addBodyVisualFromItemType(t)
    self.visuals[t] = true
    local piece = { setTextureChoice = function(_, i) hv.earSkin = i end, getItemType = function() return t end }
    table.insert(pieces, piece)
    return piece
end
function hv:removeBodyVisualFromItemType(t)
    self.visuals[t] = nil
    for i = #pieces, 1, -1 do if pieces[i]:getItemType() == t then table.remove(pieces, i) end end
end
function hv:getBodyVisuals() return list(pieces) end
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
main.skinColors = { { r = 1, g = 0.9, b = 0.7 }, { r = 0.9, g = 0.75, b = 0.6 }, { r = 0.75, g = 0.6, b = 0.45 }, { r = 0.6, g = 0.4, b = 0.3 }, { r = 0.4, g = 0.25, b = 0.17 } }
main.colorPickerSkin = {}
function main:setVisible(v) G.count("mainSetVisible" .. tostring(v)); self.visible = v end
function main:onGenderSelected(c) desc.female = c.selected == 1; G.count("gender") end
function main:onHairTypeSelected(c) desc.hair = c:getOptionData(c.selected) end
function main:onSkinColorPicked() hv.skin = self.colorPickerSkin.index - 1 end
function main:onHairColorPicked(c) G.hairColor = c end
function main:onVoiceTypeSelected() G.count("voice") end
function main:onShavedHairSelected(_, v) G.shaved = v end
function main:onChestHairSelected() end
function main:onBeardStubbleSelected() end
function main:onRandomCharacter() G.count("random"); desc.hair = "Long" end
function main:onOptionMouseDown(b) G.count("main" .. b.internal) end

local function arrayList()
    local l = { items = {} }
    function l:contains(v) for _, x in ipairs(self.items) do if x == v then return true end end return false end
    function l:add(v) table.insert(self.items, v) end
    function l:remove(v) for i, x in ipairs(self.items) do if x == v then table.remove(self.items, i) return end end end
    function l:clear() self.items = {} end
    return l
end
CharacterCreationProfession = setmetatable({}, { __index = ISPanelJoypad })
function CharacterCreationProfession:PointToSpend() return self.pointToSpend + self.cost + 4 end
function CharacterCreationProfession:create() end
function CharacterCreationProfession:prerender() end
function CharacterCreationProfession:onOptionMouseDown(b) G.count("prof" .. b.internal) end
local pr = setmetatable({ visible = false, pointToSpend = 0, cost = 0, freeTraits = arrayList() }, { __index = CharacterCreationProfession })
pr.listboxTraitSelected = { items = {} }
pr.listboxProf = { items = {} }
function pr:isTraitEnabled() return true end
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

ResourceLocation = { of = function(s) return s end }
ItemBodyLocation = { get = function(s) return s end }
local worn = {}
local clothesOn = worn
local function wornRows()
    local rows = {}
    for loc, item in pairs(worn) do rows[#rows + 1] = { getLocation = function() return loc end, getItem = function() return item end } end
    table.sort(rows, function(a, b) return a.getLocation() < b.getLocation() end)
    return rows
end
local wornView = { size = function() return #wornRows() end, get = function(_, i) return wornRows()[i + 1] end,
    getItemByIndex = function(_, i) return wornRows()[i + 1].getItem() end,
    clear = function() for loc in pairs(worn) do worn[loc] = nil end end,
    remove = function(_, item) for loc, it in pairs(worn) do if it == item then worn[loc] = nil end end end }
function desc:getWornItems() return wornView end
CharacterCreationMain = {}
local function clothing(fullType, name, tint, textures)
    local visual = { tint = { r = 0.5, g = 0.5, b = 0.5 }, choice = 0 }
    function visual:getTint() local t = self.tint; return { getRedFloat = function() return t.r end, getGreenFloat = function() return t.g end, getBlueFloat = function() return t.b end } end
    function visual:getTextureChoice() return self.choice end
    function visual:setTextureChoice(i) self.choice = i end
    function visual:getBaseTexture() return self.choice end
    function visual:setBaseTexture(i) self.choice = i end
    function visual:getDecal() return self.decal end
    function visual:setDecal(d) self.decal = d end
    local ci = {}
    function ci:getDecalGroup() return fullType == "Base.Hoodie" and "Prints" or nil end
    function ci:getAllowRandomTint() return tint end
    function ci:hasModel() return true end
    function ci:getTextureChoices() return list(textures or {}) end
    function ci:getBaseTextures() return list({}) end
    local item = { visual = visual }
    function item:getFullType() return fullType end
    function item:getDisplayName() return name end
    function item:getClothingItem() return ci end
    function item:getVisual() return self.visual end
    return item
end
function getAllDecalNamesForItem() return list({ "Skull", "Flame" }) end
SurvivorType = { Neutral = 0 }
SurvivorFactory = { CreateSurvivor = function()
    local d = { items = {} }
    function d:dressInNamedOutfit(n) self.items = n == "Biker" and { clothing("Base.Hoodie", "Hoodie"), clothing("Base.Tshirt", "T-shirt") } or {} end
    function d:getWornItems() local items = self.items; return { size = function() return #items end, getItemByIndex = function(_, i) return items[i + 1] end,
        get = function(_, i) return { getLocation = function() return i == 0 and "SweaterHat" or "TShirt" end } end } end
    return d
end }
local catalogue = { ["Base.Tshirt"] = { "T-shirt", true, { "a", "b", "c" } }, ["Base.Hoodie"] = { "Hoodie", false } }
function desc:getWornItem(loc) return worn[loc] end
function desc:setWornItem(loc, item) worn[loc] = item end
main.clothingCombo = { TShirt = combo({ { "None" }, { "T-shirt", "Base.Tshirt" }, { "Hoodie", "Base.Hoodie" } }), Hat = combo({ { "None" } }) }
main.clothingTextureCombo = { TShirt = combo({ { "1", "a" }, { "2", "b" }, { "3", "c" } }) }
main.clothingColorBtn = { TShirt = {} }
main.outfitCombo = combo({ { "Casual", "Casual" }, { "Formal", "Formal" }, { "Biker", "Biker" } })
function main:onClothingComboSelected(c, loc)
    local t = c:getOptionData(c.selected)
    worn[loc] = t and clothing(t, catalogue[t][1], catalogue[t][2], catalogue[t][3]) or nil
end
function main:onClothingColorPicked(color, _, loc) if worn[loc] then worn[loc].visual.tint = { r = color.r, g = color.g, b = color.b } end end
function main:onClothingTextureComboSelected(c, loc) if worn[loc] then worn[loc].visual.choice = c.selected - 1 end end
function main:onOutfitSelected(c) G.count("outfit" .. tostring(c:getOptionData(c.selected))) end
function main:onRandomizeOutfitClicked() G.count("randomOutfit") end
function main:disableBtn() end

local function menu(opts, isFace)
    local m = { options = opts, selectedOptions = {}, isFacePanel = isFace }
    function m:setSelectedOption(n) if self.isFacePanel then self.selectedOptions = {} end self.selectedOptions[n] = true end
    function m:removeSelectedOption(n) self.selectedOptions[n] = nil end
    function m:getSelectedOption() for n in pairs(self.selectedOptions) do return self.options[n] end end
    return m
end
local spn = {
    faceMenu = menu({ Default = { name = "Default", display = "Default", sort = "a" }, Scar = { name = "Scar", display = "Scarred", sort = "b" },
        Hidden = { name = "Hidden", display = "Hidden", locked = true } }, true),
    bodyDetailMenu = menu({ Freckles = { name = "Freckles", display = "Freckles" }, ElfMark = { name = "ElfMark", display = "Elf marking" } }, false),
}
function spn:setSelectedFace(n) self.faceMenu:setSelectedOption(n) end
function spn:setSelectedBodyDetails(names) self.bodyDetailMenu.selectedOptions = {}; for _, n in ipairs(names) do self.bodyDetailMenu.selectedOptions[n] = true end end
main.characterCustomisationPanel = spn
function main:spn_update_character_customisation() G.count("spnUpdate") end
spn:setSelectedFace("Default")

local files = {}
local fileWriter, fileReader
function fileWriter(name)
    local buf = {}
    return { write = function(_, t) buf[#buf + 1] = t end, close = function() files[name] = table.concat(buf) end }
end
function fileReader(name)
    if not files[name] then return nil end
    local lines = {}
    for l in files[name]:gmatch("[^\n]+") do lines[#lines + 1] = l end
    local i = 0
    return { readLine = function() i = i + 1; return lines[i] end, close = function() end }
end
function getModStorage()
    return { reader = function(_, name) return fileReader(name) end, writer = function(_, name) return fileWriter(name) end }
end

local tickHandlers = {}
rawset(Events, "OnTick", { Add = function(h) tickHandlers[#tickHandlers + 1] = h end,
    Remove = function(h) for i = #tickHandlers, 1, -1 do if tickHandlers[i] == h then table.remove(tickHandlers, i) end end end })
local function tick(n) for _ = 1, n do for _, h in ipairs({ unpack(tickHandlers) }) do h() end end end
Perks = { Fitness = "Fitness", Strength = "Strength" }
pr.listboxXpBoost = { items = { { text = "Fitness", item = { perk = "Fitness", level = 5 } }, { text = "Strength", item = { perk = "Strength", level = 3 } } } }
RVFBody.implants = {
    ["RVFBody.OpticImplant"] = { item = "RVFBody.OpticImplant", slot = "eyes", load = 4, kind = "cyber" },
    ["RVFBody.EyeGraft"] = { item = "RVFBody.EyeGraft", slot = "eyes", load = 1, kind = "bio" },
    ["RVFBody.HeartImplant"] = { item = "RVFBody.HeartImplant", slot = "heart", load = 6, kind = "cyber" },
    ["RVFBody.SpinalImplant"] = { item = "RVFBody.SpinalImplant", slot = "spine", load = 5, kind = "cyber" },
    ["RVFBody.LiverImplant"] = { item = "RVFBody.LiverImplant", slot = "liver", load = 4, kind = "cyber" },
    ["RVFBody.LungImplant"] = { item = "RVFBody.LungImplant", slot = "lungs", load = 4, kind = "cyber" },
}
RVFBody.canStartWith = function(h, t) return RVFBody.implants[t] ~= nil and (h == "human" or h == "halfelf") end
function getItemNameFromFullType(t) return (t:gsub("^.-%\.", "")) end
local scripts = {}
local function script(fullType, name, weight, hidden)
    local sc = { fullType = fullType, name = name, weight = weight, hidden = hidden }
    function sc:getFullName() return self.fullType end
    function sc:getDisplayName() return self.name end
    function sc:getActualWeight() return self.weight end
    function sc:isHidden() return self.hidden == true end
    function sc:getObsolete() return false end
    function sc:getNormalTexture() return { icon = self.fullType } end
    scripts[#scripts + 1] = sc
    scripts[fullType] = sc
end
script("Base.Lighter", "Lighter", 0.1)
script("Base.Matches", "Matchbox", 0.1)
script("Base.Axe", "Axe", 3)
script("Base.SecretLighter", "Lighter (dev)", 0.1, true)
function getScriptManager()
    return { getAllItems = function() return list(scripts) end, FindItem = function(_, t) return scripts[t] end,
        getModelScript = function(_, name) return TEST_BODIES[(name:gsub("^RVFBodyModel_", ""))] and {} or nil end }
end
local MAXPART = 17
local partNames = { [0] = "Hand_L", "Hand_R", "ForeArm_L", "ForeArm_R", "UpperArm_L", "UpperArm_R", "Torso_Upper", "Torso_Lower", "Head", "Neck", "Groin",
    "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R" }
BodyPartType = { MAX = { MAX = true } }
function BodyPartType.ToIndex(t) return t.MAX and MAXPART or t.index end
function BodyPartType.FromIndex(i) return { index = i } end
function BodyPartType.ToString(t) return partNames[t.index] end
function BodyPartType.getDisplayName(t) return partNames[t.index] end
function ZombRandFloat(a) return a end
local sent = {}
function sendClientCommand(_, module, command, args) sent[#sent + 1] = { module = module, command = command, args = args } end

function transformIntoKahluaTable(m) return m end
PerkFactory = { getPerkName = function(p) return p end }
local textures = {}
function getTexture(path) textures[path] = (textures[path] or 0) + 1; return { path = path, getWidth = function() return 256 end, getHeight = function() return 256 end,
    getOffsetX = function() return 0 end, getOffsetY = function() return 0 end } end
local forced = {}
function hv:setForceModel(m) forced.model = m; G.count("force") end
local bodyModels = { F_Average = true, M_Average = true, M_Athletic = true }
TEST_BODIES = bodyModels
local bodyLoaded = false
function RVFBodyModel_model(id) if not bodyLoaded then return nil end return bodyModels[id] and { id = id } or nil end
local looksSet = {}
RVFBody.Client = { setLook = function(_, look) looksSet[#looksSet + 1] = look end }
G.mouseX, G.mouseY = 0, 0
instanceItem = function(t)
    if not catalogue[t] then return nil end
    return { getBiteDefense = function() return 5 end, getScratchDefense = function() return 10 end, getInsulation = function() return 0.3 end, getActualWeight = function() return 1 end }
end

getActivatedMods = getActivatedMods or function() return { contains = function(_, id) return id == "ZombieBuddy" end } end
getTextManager = getTextManager or function() return { getFontHeight = function() return 15 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
G.screenH = 1080
getCore = getCore or function() return { getScreenHeight = function() return G.screenH end, getScreenWidth = function() return 1920 end } end
dofile(ROOT .. "RVFCreator/Core.lua")
dofile(ROOT .. "RVFCreator/Draw.lua")
dofile(ROOT .. "RVFCreator/Model.lua")
dofile(ROOT .. "RVFCreator/Sections.lua")
dofile(ROOT .. "RVFCreator/Screen.lua")
dofile(ROOT .. "RVFCreator/ElfPanel.lua")
G.fire("OnGameBoot")
local C, M = RVFCreator, RVFCreator.Model
pr:onSelectProf(profs[1])

CharacterCreationProfession.setVisible(pr, true, nil)
local S = C.Screen.instance
G.check(S ~= nil, "opening the job screen opens RVF Creator instead")
G.check(pr.visible == false, "the game's job screen stays hidden underneath")
G.same(G.calls["mainSetVisibletrue"], 1, "the game's look screen is prepared once (outfit, Spongie's refresh)")
G.check(main.visible == false, "the game's look screen stays hidden too")
G.check(CharacterCreationMain.forceUpdateCombo == true, "the game is told to fill its clothes lists on the first opening")
G.check(S.parent == MainScreen.instance, "RVF Creator sits on the main screen")
G.check((G.calls["avatar"] or 0) >= 1, "the 3D figure gets the character as soon as it is made, or the game throws every frame")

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

local Lk = C.Looks
G.check(Lk.available(), "Spongie's faces are found on the game's look screen")
local faceNames = {}
for _, f in ipairs(Lk.faces()) do faceNames[#faceNames + 1] = f.name end
G.same(table.concat(faceNames, ","), "Default,Scar", "faces are sorted and locked ones stay hidden")
Lk.setFace("Scar")
G.same(Lk.state().face, "Scar", "picking a face goes through Spongie's panel")
Lk.setDetail("ElfMark", true)
Lk.setDetail("Freckles", true)
Lk.setDetail("Freckles", false)
G.same(table.concat(Lk.state().details, ","), "ElfMark", "markings toggle on and off")

local slots = M.clothingSlots()
G.same(#slots, 1, "slots with only 'None' are left out")
M.setClothing("TShirt", 2)
G.same(M.wornAt("TShirt"):getFullType(), "Base.Tshirt", "clothes go through the game's combo")
G.check(M.canTint("TShirt"), "a tintable item offers colours")
M.setTint("TShirt", { r = 0.9, g = 0.1, b = 0.2 })
G.same(M.wornAt("TShirt").visual.tint.r, 0.9, "tint goes through the game's colour handler")
M.setTexture("TShirt", 2)
local count, current = M.textureChoices("TShirt")
G.check(count == 3 and current == 2, "texture choice goes through the game's combo")
M.setOutfit(2)
G.same(G.calls["outfitFormal"], 1, "outfits go through the game's handler")
G.same(M.wornAt("TShirt"):getFullType(), "Base.Tshirt", "an outfit with nothing in it leaves the game's choice alone")
do
    local shirt = M.wornAt("TShirt")
    local undo = M.tryOutfit("Biker", C.Wear.isFacePaint)
    G.same(M.wornAt("SweaterHat"):getFullType(), "Base.Hoodie", "an outfit tile dresses the character in the whole outfit")
    G.check(M.wornAt("TShirt") ~= shirt, "in place of what was worn")
    local roll = M.wornAt("SweaterHat")
    local putBack = M.without(C.Wear.coversHead)
    G.check(M.wornAt("SweaterHat") == nil and M.wornAt("TShirt") ~= nil, "head tiles take off a hood, not the shirt")
    putBack()
    G.check(M.wornAt("SweaterHat") == roll, "and put it back on")
    undo()
    G.check(M.wornAt("SweaterHat") == nil and M.wornAt("TShirt") == shirt, "looking away puts the old clothes back")
    M.setOutfit(3)
    G.check(M.wornAt("SweaterHat") == roll, "a click gives exactly the version the tile showed")
    M.tryOutfit("Biker", C.Wear.isFacePaint)()
    G.check(M.outfitContents("Biker")[1].item ~= roll, "and the next one is dressed anew")
    M.without(C.Wear.coversHead)
    desc:setWornItem("TShirt", shirt)
end
G.same(M.slotLabel("tw:twlegharnessover"), "Leg harness over", "joined slot names come apart")
G.same(M.slotLabel("x:leg_accessory_l"), "Leg accessory left", "l and r are sides")
G.same(M.slotLabel("x:leg_prost_r"), "Leg prosthesis right", "short words are written out")
G.same(M.slotLabel("rvfbody:cloakhood"), "Elven cloak hood", "our elven slots say so")
for id, label in pairs({ ["twa:twharnessunder"] = "Harness under", ["twa:twduffellow"] = "Duffel low", ["ODZ:odz_elbow_left"] = "Elbow left",
    ["alicesweaponsling:slingback"] = "Sling back", ["SpnOpenCloth:JACKET_ROLL"] = "Jacket, sleeves rolled", ["twa:twxlcoffin"] = "XL coffin",
    ["ltwbodylocation:LTWKnifeSheathRightThigh"] = "Knife sheath right thigh", ["deltapa:armorshelllarm"] = "Armor shell left arm" }) do
    G.same(M.slotLabel(id), label, id .. " gets a readable name")
end
do
    local half, whole = C.Live.liveFrame, { y = 0, h = 100, top = 0, bottom = 100 }
    local zoom, y = half({ zoom = 5, y = -0.5 }, whole)
    G.check(zoom == 5 and y == -0.5, "a tile in full view keeps its camera")
    zoom, y = half({ zoom = 5, y = -0.5 }, { y = 0, h = 100, top = 0, bottom = 50 })
    G.check(zoom == 15 and math.abs(y - (-0.5 - 10 / 45.25)) < 1e-9, "the upper half shows at the same size, from higher up")
end

local P = C.Presets
G.check(P.save("Ash Rowe"), "a preset saves")
G.same(#P.load(), 1, "and loads back")
local saved = P.load()[1]
G.same(saved.face, "Scar", "the preset keeps the face")
G.same(saved.details, "ElfMark", "the preset keeps markings")
G.check(saved.clothes:find("Base.Tshirt", 1, true) ~= nil, "the preset keeps clothes")
G.same(P.decode(P.encode(saved)).clothes, saved.clothes, "encode and decode round-trip")
M.setClothing("TShirt", 1)
Lk.setFace("Default")
M.setHair("Long")
local skipped = P.apply(saved)
G.same(#skipped, 0, "loading the preset skips nothing")
G.same(M.wornAt("TShirt"):getFullType(), "Base.Tshirt", "loading puts the clothes back")
G.same(M.wornAt("TShirt").visual.tint.r, 0.9, "loading puts the tint back")
G.same(Lk.state().face, "Scar", "loading puts the face back")
G.same(desc.hair, "Short", "loading puts the hair back")
saved.clothes = "TShirt~Mod.Gone~0~1~1~1"
G.same(P.apply(saved)[1], "Mod.Gone", "clothes from a missing mod are reported, not fatal")
P.save("Second")
P.delete("Ash Rowe")
G.same(#P.load(), 1, "a preset deletes")

local St = C.Start
M.setHeritage(M.heritages()[1])
pr.pointToSpend = pr.pointToSpend + 30
G.same(St.capacity(), 16, "body capacity is 2 x (Fitness + Strength) from the job and traits")
local before = M.points()
G.check(St.toggleImplant("RVFBody.OpticImplant"), "an implant can be picked")
G.same(M.points(), before - 4, "an implant costs its load in points")
St.toggleImplant("RVFBody.EyeGraft")
G.check(not St.choice.implants["RVFBody.OpticImplant"] and St.choice.implants["RVFBody.EyeGraft"], "one implant per slot: the new one replaces the old")
St.toggleImplant("RVFBody.HeartImplant"); St.toggleImplant("RVFBody.SpinalImplant"); St.toggleImplant("RVFBody.LiverImplant")
local ok, why = St.toggleImplant("RVFBody.LungImplant")
G.check(not ok and why == "capacity", "implants stop at body capacity")
M.setHeritage(M.heritages()[3])
G.same(St.implantCost(), 0, "an elf has no implant cost")
G.same(#St.implants(), 0, "and no implants to pick")
M.setHeritage(M.heritages()[1])
G.same(St.implantCost(), 16, "back to human, the picks return")

St.toggleInjury(1, "cut"); St.toggleInjury(1, "bandage")
St.toggleInjury(13, "fracture"); St.toggleInjury(13, "splint")
St.toggleInjury(8, "stitch")
G.same(St.choice.injuries[8], nil, "stitches need a deep wound first")
St.toggleInjury(5, "scratch"); St.toggleInjury(5, "scratch")
G.same(St.injuredCount(), 2, "toggling a wound off clears the part")
G.same(#St.searchItems("l"), 0, "item search waits for two letters")
local found = St.searchItems("li")
G.check(#found == 1 and found[1].type == "Base.Lighter", "pocket search finds small items only, not hidden or heavy ones")
G.check(St.addPocket("Base.Lighter", 1) and St.addPocket("Base.Matches", 1), "items go in the pockets")
G.check(not St.addPocket("Base.Axe", 1), "a heavy item is refused")
for _ = 1, 8 do St.addPocket("Base.Lighter", 1) end
G.check(math.abs(St.pocketWeight() - 0.5) < 0.001, "pockets stop at the weight limit")
St.choice.mood = "tired"

local function draws(what)
    local okDraw, err = pcall(function() S:update(); S:prerender(); S:render() end)
    G.check(okDraw, what .. " draws" .. (okDraw and "" or (": " .. tostring(err))))
    for _, z in ipairs(S.zones) do
        if z.x < 0 or z.y < 0 or z.x + z.w > S.width + 1 or z.y + z.h > S.height + 1 then G.check(false, what .. ": " .. z.key .. " is off the screen") end
    end
end
local function go(tab, page)
    S:setView("look")
    S:openTab(tab)
    if page then S:openLook(page) end
end
local function findTarget(key)
    for _, pane in pairs(S.panes) do
        local keep = pane.scroll
        for step = 0, math.ceil(pane:most() / math.max(1, pane.h * 0.7)) do
            pane.scroll = step * pane.h * 0.7
            pane:clamp()
            for y = pane.y, pane.y + pane.h - 1, 3 do
                for x = pane.x, pane.x + pane.w - 1, 5 do
                    local t = pane:targetAt(x, y)
                    if t and t.key == key then return t, x, y end
                end
            end
        end
        pane.scroll = keep
    end
end
local function press(key)
    S:prerender()
    S:render()
    for i = #S.zones, 1, -1 do
        local z = S.zones[i]
        if z.key == key then S:onMouseDown(z.x + 2, z.y + 2) return true end
    end
    return false
end
local function hoverAt(x, y, ms)
    G.mouseX, G.mouseY = x, y
    local now = 1000
    getTimestampMs = function() return now end
    S:update()
    now = now + (ms or 200)
    S:update()
end

for _, size in ipairs({ { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 }, { 1366, 768 }, { 3440, 1440 } }) do
    S:setWidth(size[1])
    S:setHeight(size[2])
    local name = size[1] .. "x" .. size[2]
    for _, tab in ipairs(C.Look.TABS) do
        go(tab.id)
        draws(name .. " " .. tab.id)
        G.check(#S.panes.left.rows > 0, tab.id .. " has something on it")
    end
    for _, page in ipairs(C.Look.PAGES) do
        go("look", page.id)
        draws(name .. " look/" .. page.id)
        G.check(#S.panes.left.rows > 1, page.id .. " has something on it")
    end
    for _, page in ipairs({ "outfits", "pockets" }) do
        S:openGrid(page)
        draws(name .. " " .. page)
    end
    S:openGrid(nil)
    S:setView("job")
    draws(name .. " job")
    for id, pane in pairs(S.panes) do G.check(pane.h >= 0 and (pane.build == nil or pane.h > 40), name .. ": " .. id .. " has room") end
end
S:setWidth(1920)
S:setHeight(1080 - S.y)
S:setView("look")
G.check(press("saved") and S.saved and #S.panes.left.rows >= 2, "Saved characters opens in the left panel")
draws("the saved list")
G.check(not S.firstBox.visible, "the name boxes make room for it")
press("saved")
G.check(not S.saved and S.firstBox.visible, "and closes again")

local Wr = C.Wear
M.setClothing("TShirt", 1)
for loc, want in pairs({ UnderwearTop = "under", ["base:calf_right"] = "shins", ShoulderHolster = "waist", ["KATTAJ1:BeltBackLeft"] = "waist", TShirt = "shirt",
    Gloves = "hands", Socks = "feet", Ears = "head", Pants = "legs", ["base:jacket_hat"] = "torso", ["base:mask_eyes"] = "face", ["rvfbody:mail"] = "vest",
    ["base:left_wrist"] = "wrists", ["base:ankle_holster"] = "feet", ["base:full_suit_head"] = "body", ["base:long_skirt"] = "legs" }) do
    G.same(Wr.groupOf(loc).id, want, loc .. " sits under " .. want)
end
G.same(M.slotLabel("AZ:HeadExtraHair"), "Head extra hair", "a mod slot with no translation gets a readable name")
go("look")
local chartT = findTarget("wear:shirt")
G.check(chartT ~= nil, "the clothes chart shows a square for the shirt")
chartT.click()
G.same(S.camera, "torso", "picking a square moves the camera to that part")
G.same(S.wearSlot, "TShirt", "and opens its first slot")
local t, tx, ty = findTarget("item:TShirt:3")
G.check(t ~= nil, "a clothing slot shows its items as tiles")
hoverAt(tx, ty)
G.check(M.wornAt("TShirt") and M.wornAt("TShirt"):getFullType() == "Base.Hoodie", "pointing at an item puts it on the figure")
G.check(S.trying ~= nil, "the figure shows what is being tried on")
draws("an item being tried on")
hoverAt(1, 1)
G.same(M.wornAt("TShirt"), nil, "moving away takes it off again")
hoverAt(tx, ty)
S:onMouseDown(tx, ty)
hoverAt(1, 1)
G.same(M.wornAt("TShirt"):getFullType(), "Base.Hoodie", "clicking keeps it on after the pointer leaves")
local off = findTarget("takeoff")
G.check(off ~= nil, "a worn piece can be taken off from its card")
off.click()
G.same(M.wornAt("TShirt"), nil, "and it comes off")
S.boxes.grid:setText("hood")
S.boxes.grid.onTextChange(S.boxes.grid)
G.check(findTarget("item:TShirt:3") ~= nil and findTarget("item:TShirt:2") == nil, "the clothes search looks through every slot")
S:openGrid(nil)

go("look", "hair")
G.same(S.camera, "face", "the hair page zooms the camera to the face")
desc.hair = "Short"
t, tx, ty = findTarget("hair:Long")
hoverAt(tx, ty)
G.same(desc.hair, "Long", "hair is tried on while pointed at")
S:setView("job")
G.same(desc.hair, "Short", "changing page puts the old hair back")
local strongTile = findTarget("trait:strong")
G.check(strongTile and strongTile.card and strongTile.card.title == "strong", "traits are tiles with a hover card")
local _, sxx, syy = findTarget("trait:strong")
hoverAt(sxx, syy)
draws("a trait pointed at")

go("look")
local first = findTarget("heritage:human")
first.click()
G.same(M.heritage().id, "human", "clicking a people tile picks it")
G.check(first.card and first.card.title ~= nil, "people tiles say what you get")
S:render()
G.check(M.previewing == nil and M.heritage().id == "human", "drawing the people tiles leaves the character's own people alone")

local lp = S.panes.left
lp.total = 5000
lp.scroll = 0
local sx, sy = lp:thumb()
G.check(sx ~= nil, "a long page has a scrollbar")
G.mouseX, G.mouseY = sx + 2, sy + 2
S:onMouseDown(sx + 2, sy + 2)
G.mouseY = sy + 100
S:onMouseMove()
S:onMouseUp()
G.check(lp.scroll > 0, "dragging the scrollbar scrolls")
lp:measure()

local Bd = C.Body
go("look", "body")
bodyLoaded = false
Bd.set("Average")
G.check(Bd.pending ~= nil, "the body waits while its model is still loading")
bodyLoaded = true
S:update()
G.same(forced.model and forced.model.id, M.isFemale() and "F_Average" or "M_Average", "our body shows in the preview once loaded")
local builds = Bd.builds()
local ready = {}
for _, b in ipairs(builds) do if b.ready then ready[#ready + 1] = b.build end end
G.check(#builds == 6 and #ready >= 2, "builds that aren't made yet are listed but not ready")
Bd.set(Bd.GAME)
G.same(forced.model, nil, "the game body clears ours")
Bd.set("Average")

go("look", "hair")
desc.hair = "Short"
for _ = 1, 4 do S:render() end
local shown = 0
for _, m in ipairs(S.livePool or {}) do if m.visible and m.liveKey then shown = shown + 1 end end
G.check(shown >= 2, "hair tiles show a live 3D model of each style")
G.same(desc.hair, "Short", "drawing the tiles leaves the character's own hair alone")
S:setView("job")
S:render()
shown = 0
for _, m in ipairs(S.livePool or {}) do if m.visible then shown = shown + 1 end end
G.same(shown, 0, "the style models hide on other pages")

go("look", "hair")
local starT = findTarget("hair:Long")
starT.rightClick()
G.check(C.Favourites.starred("hair:Long"), "right-click stars a style")
G.check(#S.panes.left.rows >= 5, "starred styles get their own row at the top")
findTarget("hair:Short").click()
G.same(C.Favourites.recent("hair")[1], "hair:Short", "a picked style goes to Recently picked")
starT.rightClick()
G.check(not C.Favourites.starred("hair:Long"), "right-click again unstars it")

desc.hair = "Short"
S.locks = { face = true }
S:randomise()
G.same(desc.hair, "Short", "Randomise keeps the hair when face and hair is locked")
S.locks = nil
S:randomise()
G.same(desc.hair, "Long", "and changes it when unlocked")
press("keep")
G.check(S.lockMenu, "the button next to Randomise opens the keep menu")
G.check(press("lock:clothes") and S.locks and S.locks.clothes, "ticking Clothes keeps the clothes")
G.check(S.lockMenu, "and the menu stays open for more")
G.check(S:keepText():find("clothes", 1, true) ~= nil, "the button says what is kept")
S.locks = nil
S.lockMenu = nil
desc.hair = "Short"

go("look")
M.setClothing("TShirt", 3)
Wr.choose(S, Wr.group("shirt"), "TShirt")
local skull = findTarget("decal:Skull")
G.check(skull ~= nil, "a printed hoodie offers its prints")
skull.click()
G.same(M.wornAt("TShirt"):getVisual():getDecal(), "Skull", "clicking a print puts it on")
findTarget("sort:light").click()
G.same(S.panes.grid.sort, "light", "clothes can be sorted")
S.panes.grid.sort = nil
S:openGrid("outfits")
local biker = findTarget("outfit:Biker")
G.check(biker and biker.card.lines[1][2]:find("Hoodie", 1, true), "outfit cards say what is in the outfit")
G.check(biker and biker.live and biker.live.kind == "outfit" and biker.tryOn ~= nil, "and show the character in it, head to toe")

HydeCoJobFair = { JOBS = { nomad = { sector = "Travel" } } }
S:openGrid(nil)
S:setView("job")
G.check(findTarget("sector:Travel") ~= nil, "Job Fair jobs can be filtered by sector")
findTarget("sector:Travel").click()
G.check(findTarget("job:nomad") ~= nil and findTarget("job:doctor") == nil, "a sector shows only its jobs")
S.panes.jobs.jobSector = nil
HydeCoJobFair = nil
S:rebuild()
findTarget("ready:open").click()
local drifter = findTarget("arch:drifter")
G.check(drifter and drifter.card and #drifter.card.lines >= 3, "ready-made starts say what you get")
drifter.click()
G.same(M.profession() and M.profession():getUIName(), "unemployed", "a ready-made start sets the job")
G.same(C.Start.choice.mood, "roughNight", "and the mood")
S:history(-1)

go("look", "haircolour")
local pick
for _, r in ipairs(S.panes.left.rows) do if r.h and r.h > 100 and r.hit then pick = r end end
G.check(pick ~= nil, "hair colour has a free colour picker")
local cell = pick.hit(20, 20)
cell.click()
local hc = M.hairColor()
G.check(hc ~= nil, "clicking the picker sets the hair colour")
local hueT = pick.hit(14 * 15 + 14, 40)
G.check(hueT ~= nil and hueT.key:find("hue", 1, true), "the hue strip changes the picker's colour range")

C.Start.choice.mood = "tired"
go("mood")
local bars = C.Sections.moodBars(C.Kit.mood("tired"))
G.same(bars[1].level, 6, "the mood bars show how tired you start")
G.same(bars[2].level, 7, "and how much endurance you have")

S.avatar.events = {}
G.check(press("poses") and press("pose:sneak"), "poses open from the button under the figure")
G.check(not S.poseMenu, "picking one closes the list")
for _ = 1, 12 do S:update() end
G.same(S.avatar.vars and S.avatar.vars.Ext, 42201, "Sneak picks our sneak pose")
G.same(S.avatar.events[#S.avatar.events], "EventDoExt", "and plays it after going back to standing")
G.same(S.pose, "sneak", "the button keeps saying Sneak")
S:setPose("wave")
G.same(S.pose, "idle", "a one-off move like Wave goes back to standing")
do
    S:setPose("walk")
    S:randomise()
    G.same(S.pose, "idle", "Randomise puts the figure back to standing")
    for _ = 1, 20 do S:stepPose() end
    S:setCamera("full")
    S.nextFidget = 0
    S:fidget(1)
    for _ = 1, 3 do S:stepPose() end
    G.check(S.avatar.vars.Ext > 42220, "a standing figure moves now and then, with moves of our own")
    S.nextFidget = 0
    S:setCamera("face")
    S:fidget(1)
    G.same(#S.poseSteps, 0, "but holds still for the close-up of the face")
    S:setCamera("full")
end
G.same(C.Sections.presetSummary({ heritage = "gone", job = "" }), "gone", "a saved character from another mod list keeps its raw name")
G.same(C.Sections.presetSummary({ heritage = M.heritages()[2].id, job = tostring(profs[1]:getType()) }), M.heritages()[2].name .. ", " .. profs[1]:getUIName(), "saved characters show names, not ids")
S:setPose("idle")
for _ = 1, 12 do S:update() end

local H = C.History
desc.hair = "Short"
H.reset()
G.check(not H.canUndo() and not H.canRedo(), "nothing to undo when the creator opens")
go("look", "hair")
local ht, hx, hy = findTarget("hair:Long")
S:onMouseDown(hx, hy)
G.same(desc.hair, "Long", "clicking a hairstyle keeps it")
G.check(H.canUndo(), "a kept change can be undone")
S:history(-1)
G.same(desc.hair, "Short", "Undo puts the old hair back")
G.check(H.canRedo(), "and it can be redone")
ctrlDown = true
S:onKeyRelease(Keyboard.KEY_Y)
G.same(desc.hair, "Long", "Ctrl+Y redoes")
S:onKeyRelease(Keyboard.KEY_Z)
G.same(desc.hair, "Short", "Ctrl+Z undoes")
ctrlDown = false
S:history(1)
go("look", "hair")
S:resetView()
G.same(desc.hair, "Short", "Reset puts the face and hair back to how they were")
S:history(-1)
G.same(desc.hair, "Long", "and Undo takes the reset back")

C.Start.choice.mood = "tired"
local lighters = C.Start.choice.pockets["Base.Lighter"]
C.Start.choice.injuries[1] = { cut = true, bandage = true }
local snap = C.Presets.capture("Share Test")
local code = C.Presets.toCode(snap)
G.check(code:match("^RVF1%.[%w%-_]+$") ~= nil, "a share code is one line of plain letters")
local back = C.Presets.fromCode("  " .. code .. "\n")
G.same(back and C.Presets.encode(back), C.Presets.encode(snap), "a share code reads back to the same character")
G.same(C.Presets.fromCode("hello"), nil, "text that isn't a code is refused")
local odd = C.Presets.capture("Zo%e")
G.same(C.Presets.fromCode(C.Presets.toCode(odd)).name, "Zo%e", "percent signs survive the code")

C.Start.reset()
desc.hair = "Short"
local partial = C.Presets.decode(C.Presets.encode(snap))
partial.hair = "Long"
C.Presets.apply(partial, { kit = true })
G.same(desc.hair, "Short", "loading only the kit leaves the hair alone")
G.same(C.Start.choice.mood, "tired", "and brings back the mood")
G.same(C.Start.choice.injuries[1] and C.Start.choice.injuries[1].cut, true, "the injuries")
G.check(lighters and C.Start.choice.pockets["Base.Lighter"] == lighters, "and the pockets")
C.Presets.apply(partial, { face = true })
G.same(desc.hair, "Long", "loading the face part changes the hair")

go("look")
S:showSaved(true)
local copy = findTarget("button:" .. "Copy share code")
G.check(copy ~= nil, "the saved page has a Copy share code button")
copy.click()
G.check(clip:match("^RVF1%.") ~= nil, "Copy share code puts a code on the clipboard")
desc.hair = "Short"
clip = C.Presets.toCode(partial)
S.panes.left.loadParts = { face = true }
findTarget("button:" .. "Paste share code").click()
G.same(desc.hair, "Long", "Paste share code loads the picked parts")
G.check(not S.saved, "loading a character closes the saved list")

scripts["RVFBodyModel.Ears_M_WoodElf_Neutral"] = {}
TEST_BODIES["M_ElfSlender"] = true
TEST_BODIES["F_ElfSlender"] = true
desc.female = false
Bd.setAuto()
M.setHeritage(M.heritages()[3])
S:changed()
G.same(M.heritage().id, "woodelf", "test character is a wood elf")
G.same(Bd.id(), "M_ElfSlender", "an elf with no body picked gets the elf build")
G.check(hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "the preview shows elf ears")
C.Body.set(C.Body.GAME)
G.check(not hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "the game's own body gets no elf ears")
C.Body.setAuto()
G.check(hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "and they are back with one of our bodies")
Bd.set("Average")
G.same(Bd.id(), "M_Average", "picking a build overrides the elf default")
Bd.setAuto()
local worn
RVFBodyModel = { heads = function(sex, _, body) return body == "M_ElfSlender" and { { id = sex .. "_HighElf", name = "High elf", default = true }, { id = sex .. "_Vic", name = "Vic" } } or {} end,
    previewHead = function(_, look, _, _, painted) worn = look.body == "M_ElfSlender" and (look.head or not painted and "M_HighElf") or nil; return worn ~= nil end }
do
    local plain, seen = RVFBodyModel.previewHead, {}
    RVFBodyModel.previewHead = function(...) seen[#seen + 1] = desc.hair; return plain(...) end
    local before = desc.hair
    S:dressLive(S:newLiveModel(), { kind = "hair", id = "Long" })
    G.check(seen[1] == "Long" and seen[#seen] == before and desc.hair == before, "a hair tile chooses the head for its own style, then for the style worn")
    RVFBodyModel.previewHead = plain
end
do
    local clock, ms, dressed = getTimestampMs, 1000, 0
    getTimestampMs = function() return ms end
    local tile = S:newLiveModel()
    tile.liveKey = "hair:Long#1"
    local plain = tile.setSurvivorDesc
    tile.setSurvivorDesc = function(...) dressed = dressed + 1; return plain(...) end
    local pool, listed = S.livePool, S.liveSeen
    S.livePool, S.liveSeen = { tile }, { { live = { kind = "hair", id = "Long" }, x = 0, y = 0, w = 50, h = 50, top = 0, bottom = 50 } }
    local loading = bodyLoaded
    bodyLoaded = false
    S:dressLive(tile, S.liveSeen[1].live)
    S:placeLive()
    G.same(dressed, 1, "a small picture whose body is still loading isn't dressed on every frame")
    ms = ms + 500
    S:placeLive()
    G.same(dressed, 2, "but it is tried again a little later")
    bodyLoaded = true
    ms = ms + 500
    S:placeLive()
    ms = ms + 700
    S:placeLive()
    G.same(dressed, 4, "and dressed twice once the body is there, because its versions load last")
    ms = ms + 5000
    S:placeLive()
    G.same(dressed, 4, "then left alone")
    bodyLoaded, S.livePool, S.liveSeen, getTimestampMs = loading, pool, listed, clock
end
do
    local plain = RVFBodyModel.previewHead
    RVFBodyModel.previewHead = function(human, look)
        local body
        for _, piece in ipairs(pieces) do if piece:getItemType() == "RVFBodyModel.Body" then body = piece end end
        body = body or human:addBodyVisualFromItemType("RVFBodyModel.Body")
        body.head = look.head
        return true
    end
    hv:addBodyVisualFromItemType("RVFBody.Scar")
    local function copied() local out = {}; for i, piece in ipairs(pieces) do out[i] = piece end return out end
    Bd.setHead("M_Vic")
    local tilePieces = copied()
    Bd.setHead("M_HighElf")
    local kept = 0
    for _, piece in ipairs(tilePieces) do if piece.head == "M_Vic" then kept = kept + 1 end end
    G.same(kept, 1, "a picture dressed with one head keeps it when the next one is dressed, though the game shares the pieces")
    G.check(hv.visuals["RVFBody.Scar"], "and pieces of other mods stay on")
    hv:removeBodyVisualFromItemType("RVFBody.Scar")
    hv:removeBodyVisualFromItemType("RVFBodyModel.Body")
    RVFBodyModel.previewHead = plain
    Bd.setHead(nil)
end
do
    local tone
    RVFBodyModel.wearPiece = function(_, target, look, heritage) tone = target .. " " .. tostring(look.skin ~= nil) .. " " .. heritage end
    local pick = RVFBodyModel.previewHead
    RVFBodyModel.previewHead = function() return false end
    Bd.apply()
    G.check(tone and tone:find("^RVFBodyModel%.Ears_"), "the body mod puts the ears on, so that they take the skin's tone")
    RVFBodyModel.wearPiece, RVFBodyModel.previewHead = nil, pick
    Bd.apply()
end
do
    local Fc = C.Face
    local function page(id) for _, p in ipairs(C.Look.PAGES) do if p.id == id then return p end end end
    local function offered(id) return page(id).when() == true end
    local before = Fc.look
    Fc.look, Fc.kept = nil, nil
    Bd.setHead("M_Vic")
    G.check(not offered("lines") and not offered("makeup") and not offered("eyes"), "a sculpted head that can't show details gets no pages for them")
    RVFBodyModel_paintsDetails = function(id) return id ~= "M_Bare" end
    G.check(offered("lines") and offered("makeup") and offered("eyes"), "one that can show them gets lines, makeup and eye colour")
    G.check(not offered("brows"), "but not the painted face's eyebrows")
    G.same(page("eyes").value(S), "This face's own", "its eyes start as made")
    Fc.setHeadEyes({ r = 0.32, g = 0.52, b = 0.82 })
    local worn = C.FaceKit.pieces(Fc.look, false, { tone = 1 })
    G.check(#worn == 1 and worn[1].type == "RVFCreator.RVFFace_HeadEyes" and worn[1].tint.b == 0.82, "an eye colour for a sculpted head is worn without the painted face's eyes")
    Fc.setDetail("scarA", 2)
    local text = Fc.encode(Fc.look)
    local back = Fc.decode(text)
    G.check(back.headEyes == 1 and math.abs(back.headEyesColour.b - 0.82) < 0.01 and back.scarA == 2, "saved characters keep the head's eye colour and scars")
    local old = text:gsub("%.[^%.]+%.[^%.]+$", "")
    G.check(Fc.decode(old).headEyes == 0 and Fc.decode(old).scarA == 2, "characters saved before that still load")
    Bd.pickHead("M_HighElf")
    G.check(Fc.get("scarA") == 2 and Fc.headEyes(), "another sculpted head keeps them")
    Fc.setHeadEyes(nil)
    local aged = C.FaceKit.pieces({ face = 0, age = 3 }, false, { tone = 1, own = true })
    G.check(#aged == 2 and aged[2].type == "RVFCreator.RVFFace_Relief" and aged[2].tint.g > aged[1].tint.g and aged[2].texture == 2, "wrinkles on a sculpted head get lit edges under their shadows")
    G.check(#C.FaceKit.pieces(Fc.look, false, { tone = 1 }) == 1 and Fc.get("scarA") == 2, "the head's own eyes come back alone")
    Fc.set("face", 3)
    G.check(Bd.paintedFace(), "a painted face is worn")
    Bd.pickHead("M_Vic")
    G.check(Fc.get("face") == 0 and Fc.get("scarA") == 2, "going back to a sculpted head keeps the scar")
    Bd.paintFace()
    G.same(Fc.get("face"), 3, "and the painted face picked before comes back")
    Bd.pickHead("M_Bare")
    G.same(Fc.look, nil, "a head that can't show details drops them")
    local grid, live = C.Widgets.grid, nil
    C.Widgets.grid = function(tiles, ...)
        for _, tile in ipairs(tiles) do if tile.key == "scarA:2" then live = tile.live end end
        return grid(tiles, ...)
    end
    C.Sections.faceDetails(S)
    C.Widgets.grid = grid
    G.check(live and live.kind == "face", "scars are shown as small 3D pictures close to the face")
    RVFBodyModel_paintsDetails, Fc.look, Fc.kept = nil, before, nil
    Bd.setHead(nil)
    Fc.apply()
end
do
    local item = { getFullType = function() return "SPNCC.DefaultFace" end }
    local update, random = main.spn_update_character_customisation, main.onRandomCharacter
    function main:spn_update_character_customisation() update(self); if spn.faceMenu.selectedOptions.Default then clothesOn["SPNCC:Face"] = item end end
    function main:onRandomCharacter() random(self); clothesOn["SPNCC:Face"] = item end
    S:randomise()
    G.same(desc:getWornItem("SPNCC:Face"), nil, "Randomise leaves no default face of the other mod on our bodies")
    C.Looks.setFace("Default")
    G.same(desc:getWornItem("SPNCC:Face"), nil, "nor does picking it")
    Bd.set(Bd.GAME)
    G.same(desc:getWornItem("SPNCC:Face"), item, "the game's own body gets it back")
    Bd.setAuto()
    G.same(desc:getWornItem("SPNCC:Face"), nil, "and one of ours takes it off again")
    C.Looks.setFace("Scar")
    clothesOn["SPNCC:Face"] = { getFullType = function() return "SPNCC.FaceScar" end }
    Bd.apply()
    G.check(desc:getWornItem("SPNCC:Face") ~= nil, "a face that was picked stays on")
    clothesOn["SPNCC:Face"] = nil
    main.spn_update_character_customisation, main.onRandomCharacter = update, random
    C.Looks.setFace("Default")
    C.Face.reset()
    Bd.setHead(nil)
end
S:setView("look")
G.check(not Bd.paintedFace(), "a new character starts without the face mod's random face")
C.Looks.setFace("Scar")
S:changed()
G.same(worn, nil, "a photo face stays on the body's own head")
C.Looks.setFace("Default")
S:changed()
G.same(worn, "M_HighElf", "an elf wears the usual head of its people")
G.check(not hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "and no separate ears")
findTarget("head:M_Vic").click()
G.same(worn, "M_Vic", "another head can be picked")
G.same(Bd.look().head, "M_Vic", "and goes with the character")
G.check(findTarget("page:kitface") == nil, "painted faces are not offered on a sculpted head")
G.check(findTarget("page:lines") == nil and findTarget("page:makeup") == nil, "nor are lines and makeup, which smear on it")
local withHead = C.Presets.decode(C.Presets.encode(C.Presets.capture("h")))
local tile = findTarget("head:painted")
local undo = tile.tryOn()
G.check(worn == nil and C.Face.usingFace(), "pointing at the painted face shows one")
undo()
G.check(worn == "M_Vic" and not C.Face.usingFace(), "and leaving it brings the sculpted head back")
tile.click()
G.same(worn, nil, "the painted face takes the head off")
G.check(findTarget("page:kitface") ~= nil and hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "and brings the faces and ears back")
do
    local w, h = S.width, S.height
    for _, size in ipairs({ { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 } }) do
        S:setWidth(size[1])
        S:setHeight(size[2])
        S:layout()
        S:changed()
        draws("a painted face at " .. size[1])
        local left, y, after = S.panes.left, 0, nil
        for _, r in ipairs(left.rows) do
            y = y + r.h
            local target = r.hit and r.hit(1, 1, left:inner())
            if after == nil and target and target.key == "page:hair" then after = false elseif after == false then after = y end
        end
        G.check(after and after <= left.h, "the hair names are on screen under a painted face at " .. size[1])
    end
    S:setWidth(w)
    S:setHeight(h)
    S:layout()
    S:changed()
end
findTarget("page:kitface").click()
G.check(findTarget("kitface:1") ~= nil, "which have their own page")
S:openLook(nil)
C.Presets.apply(withHead, { face = true })
G.same(worn, "M_Vic", "a saved character keeps its head")
local kitLook = C.Face.look
Bd.head, C.Face.look = nil, C.Face.defaultLook()
S:changed()
G.check(worn == nil and Bd.shownHead() == nil and findTarget("page:kitface") ~= nil, "a painted face keeps the body's own head until a head is picked, as in the game")
C.Face.set("face", 3)
C.Face.setDetail("scarA", 2)
findTarget("head:M_Vic").click()
G.same(worn, "M_Vic", "a picked head wins over a painted face")
G.check(not Bd.paintedFace() and not C.Face.using(), "and takes the painted face off, so that other peoples show a sculpted head as well")
findTarget("head:painted").click()
G.check(C.Face.get("face") == 3 and C.Face.get("scarA") == 2, "the painted face that was on before comes back")
findTarget("head:M_Vic").click()
C.Looks.setFace("Scar")
findTarget("head:M_Vic").click()
G.check(not Bd.paintedFace(), "a picked head takes the other mod's face off too")
C.Face.set("face", 2)
S:randomise()
G.check(not Bd.paintedFace() and Bd.shownHead() ~= nil or #Bd.heads() == 0, "Randomise leaves no painted face under a sculpted head")
C.Face.look = kitLook
S:randomise()
Bd.setAuto()
S:changed()
G.check(worn == Bd.shownHead().id, "the page and the figure agree on the head after Randomise")
S:openLook("beard")
desc.female = true
S:changed()
G.same(S.lookPage, nil, "the beard page closes on a woman")
desc.female = false
RVFBodyModel = nil
Bd.head = nil
Bd.set("Average")
G.same(C.Job.ownText("Keeps books.\nAccountant\nOrganized\n", "Accountant, Organized"), "Keeps books.", "a job's text drops the trait names the card already lists")
M.setHeritage(M.heritages()[1])
S:changed()
G.check(not hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "a human has no elf ears")
M.setHeritage(M.heritages()[3])
S:changed()
Bd.clear()
G.check(not hv.visuals["RVFBodyModel.Ears_M_WoodElf_Neutral"], "ears come off before the game takes the character")
RVFBody.SKIN_TONES = { { id = "Skin01", rgb = { 241, 212, 190 }, game = 1 }, { id = "Skin02", rgb = { 224, 183, 150 }, game = 2 },
    { id = "Skin03", rgb = { 196, 146, 108 }, game = 3 }, { id = "Skin04", rgb = { 150, 100, 68 }, game = 4 },
    { id = "Skin05", rgb = { 96, 62, 44 }, game = 5 }, { id = "WoodElfBark", rgb = { 112, 80, 56 } }, { id = "WoodElfFawn", rgb = { 214, 176, 136 } } }
function RVFBody.skinTones(h)
    local ids = h == "woodelf" and { "WoodElfFawn", "WoodElfBark", "Skin03" } or { "Skin01", "Skin02", "Skin03", "Skin04", "Skin05" }
    local out = {}
    for _, id in ipairs(ids) do
        for _, t in ipairs(RVFBody.SKIN_TONES) do
            if t.id == id then out[#out + 1] = { id = t.id, rgb = t.rgb, game = t.game, nameKey = "UI_rvfbody_tone_" .. t.id } end
        end
    end
    return out
end
S:changed()
G.same(C.Tones.current().id, "WoodElfFawn", "a wood elf starts on a wood elf tone")
go("look")
local barkTile = findTarget("tone:WoodElfBark")
G.check(barkTile ~= nil, "the Body step offers the wood elf tones")
if barkTile then barkTile.click() end
S:changed()
G.same(C.Tones.saved(), "WoodElfBark", "picking an elf tone keeps it")
G.same(M.skinIndex(), 5, "and the preview uses the nearest game skin")
do
    local shown
    RVFBodyModel = { previewHead = function(_, look) shown = look; return true end }
    Bd.setAuto()
    G.same(shown and shown.skin, "WoodElfBark", "the figure's head and body get the picked elf tone")
    Bd.clear()
    G.check(shown.body == Bd.GAME and shown.skin == nil, "and the game's own body gets none")
    RVFBodyModel = nil
end
G.same(C.Presets.capture("x").tone, "WoodElfBark", "saved characters keep the tone")
M.setHeritage(M.heritages()[1])
S:changed()
G.same(C.Tones.saved(), "Skin05", "a human can't keep an elf tone and gets the matching human one")
RVFBody.skinTones = nil
local heightSet = {}
function RVFBodyModel_previewHeightUI(_, f) heightSet[#heightSet + 1] = f end
local Ht = C.Height
Ht.reset()
G.check(Ht.available(), "height is offered with our body mod")
G.same(Ht.current(), 100, "a human starts at normal height")
M.setHeritage(M.heritages()[2])
G.same(Ht.current(), 106, "a high elf starts taller")
Ht.set(120)
G.same(Ht.current(), 110, "height stays inside the heritage's range")
S:changed()
G.same(heightSet[#heightSet], 1.1, "the preview figure takes the height")
G.same(C.Presets.capture("x").height, "110", "saved characters keep the height")
M.setHeritage(M.heritages()[3])
G.same(Ht.current(), 101, "changing heritage pulls the height into the new range")
M.setHeritage(M.heritages()[1])
Ht.reset()
RVFBodyModel_previewHeightUI = nil
M.setHeritage(M.heritages()[1])
TEST_BODIES["M_ElfSlender"] = nil
TEST_BODIES["F_ElfSlender"] = nil

S.firstBox:setText("Robin")
getTimestampMs = function() return 1000 end
S:play()
G.same(desc.first, "Robin", "the typed name reaches the character")
G.same(G.calls["mainNEXT"], 1, "Play runs the game's own start once")
G.same(forced.model, nil, "the preview body is cleared before the game takes the character")
G.check(C.Screen.instance == nil, "RVF Creator closes on Play")

CharacterCreationProfession.setVisible(pr, true, nil)
C.Screen.instance:back()
G.same(G.calls["profBACK"], 1, "Back goes through the game's own back button")

G.same(#sent, 0, "nothing is sent before the game starts")
local bodyParts = {}
local function bodyPart(i)
    local p = { i = i, flags = {} }
    for _, m in ipairs({ "setScratched", "setCut", "setDeepWounded", "setDeepWoundTime", "setBurned", "setFractureTime", "setStitched", "setStitchTime",
        "setSplint", "setSplintItem", "setBandaged", "setBleeding", "setBleedingTime" }) do
        p[m] = function(self, ...) self.flags[m] = { ... } end
    end
    function p:HasInjury() return self.flags.setCut ~= nil or self.flags.setScratched ~= nil end
    function p:getFractureTime() return self.flags.setFractureTime and self.flags.setFractureTime[1] or 0 end
    function p:bandaged() return self.flags.setBandaged ~= nil end
    function p:getBurnTime() return 0 end
    return p
end
for i = 0, MAXPART - 1 do bodyParts[i] = bodyPart(i) end
local statsSet = {}
local function statDef(lo, hi) return { getMinimumValue = function() return lo end, getMaximumValue = function() return hi end, lo = lo } end
CharacterStat = { FATIGUE = statDef(0, 1), ENDURANCE = statDef(0, 1), HUNGER = statDef(0, 1), THIRST = statDef(0, 1), UNHAPPINESS = statDef(0, 100), BOREDOM = statDef(0, 100), STRESS = statDef(0, 1) }
local inventory = {}
local playerMD = {}
local player = {
    getHoursSurvived = function() return 0 end,
    getModData = function() return playerMD end,
    isAlive = function() return true end,
    getBodyDamage = function() return { getBodyPart = function(_, t) return bodyParts[t.index] end } end,
    getStats = function() return { set = function(_, st, v) statsSet[st] = v end } end,
    getInventory = function() return { AddItem = function(_, t) inventory[#inventory + 1] = t; return { type = t } end } end,
}
G.players[1] = player
G.fire("OnGameStart")
tick(St.WAIT_TICKS - 1)
G.same(#sent, 0, "the kit waits a moment after the game starts")
tick(1)
G.same(looksSet[1] and looksSet[1].body, desc.female and "F_Average" or "M_Average", "the chosen body goes to RVF Body for everyone to see")
G.check(#sent == 2 and sent[1].command == "startKit" and sent[2].module == "RVFBody" and sent[2].command == "startImplants", "then sends the kit and the implants once")
G.same(#sent[2].args.types, 4, "all four picked implants are asked for")
tick(200)
G.same(#sent, 2, "nothing is sent twice")

dofile(SERVER .. "RVFCreator_Server.lua")
G.fire("OnClientCommand", "RVFCreator", "startKit", player, sent[1].args)
G.check(bodyParts[1].flags.setCut and bodyParts[1].flags.setCut[2] == true, "the server cuts the right hand, without infection")
G.same(bodyParts[1].flags.setBandaged[4], "Base.Bandage", "the bandage is a real bandage item, so taking it off gives it back")
G.check(bodyParts[13].flags.setFractureTime and bodyParts[13].flags.setSplint, "the left shin is fractured and splinted")
G.same(bodyParts[13].flags.setSplintItem[1], "Base.Splint", "with a splint item")
G.same(statsSet[CharacterStat.FATIGUE], 0.6, "mood sets fatigue as a share of its range")
G.same(#inventory, 5, "pockets are filled on the server")
bodyParts[1].flags = {}
G.fire("OnClientCommand", "RVFCreator", "startKit", player, sent[1].args)
G.check(bodyParts[1].flags.setCut == nil, "a second request is ignored")
G.fire("EveryOneMinute")
G.fire("EveryOneMinute")
G.check(bodyParts[1].flags.setCut ~= nil, "wounds the game wiped at spawn are put back")
local fractureCalls = bodyParts[13].flags.setFractureTime
G.fire("EveryOneMinute"); G.fire("EveryOneMinute")
G.check(bodyParts[13].flags.setFractureTime == fractureCalls, "wounds still there aren't doubled")

local wireParts = {}
for i = 0, MAXPART - 1 do wireParts[i] = bodyPart(i) end
playerMD = {}
local K = C.Kit
K.applyInjuries({ getBodyDamage = function() return { getBodyPart = function(_, t) return wireParts[t.index] end } end },
    { ["99"] = { cut = true }, ["8"] = { fracture = true, splint = true }, x = { cut = true } })
G.check(wireParts[8].flags.setFractureTime and not wireParts[8].flags.setSplint, "no splint on the head, and bad part numbers are ignored")
local FK = C.FaceKit
G.same(FK.clean({ face = 9 }), nil, "a face number past the list is refused")
G.same(FK.clean({ face = 2, eyeL = { r = 2, g = 0, b = 0 } }).eyeL, nil, "eye colours outside 0..1 are dropped")
local pieces = FK.pieces({ face = 2, brows = 3, eyeL = { r = 0.1, g = 0.2, b = 0.3 }, eyeR = { r = 0.3, g = 0.2, b = 0.1 } }, true, { tone = 4 })
G.same(#pieces, 4, "our face has a base, two eyes and brows")
G.same(pieces[1].type .. ":" .. pieces[1].texture, "RVFCreator.RVFFace_Base_F:9", "the base texture follows face and skin tone")
G.same(pieces[3].tint.r, 0.3, "each eye keeps its own colour")
G.same(FK.pieces({ face = 2, brows = 0 }, true, { tone = 4, own = true })[1].texture, 49, "our own bodies get the face in their skin colour")
do
    local before, visual = RVFBodyModel, { getSkinTextureIndex = function() return 2 end }
    RVFBodyModel = { toneColour = function(id) if id == "DarkElfAsh" then return 158, 149, 162 end end }
    local base = FK.pieces({ face = 2, brows = 0, age = 1 }, true, FK.skin(visual, true, "DarkElfAsh"))
    G.check(base[1].texture == 145 and base[1].tint.r == 1, "every elven tone has its own face pictures, which the game doesn't tint")
    G.check(base[2].tint.b > base[2].tint.r * 0.8, "and its age lines")
    G.same(FK.pieces({ face = 2, brows = 0 }, true, FK.skin(visual, true, "DarkElfSlate"))[1].texture, 47, "a tone that isn't painted yet keeps the nearest skin")
    G.same(FK.skin(visual, false, "DarkElfAsh").colour, nil, "the game's own body never takes an elven tone")
    RVFBodyModel = before
end
do
    local function human(mark)
        local visual = { getItemType = function() return mark and "RVFBodyModel.Body" or "Base.Hat" end, getAlternateModelName = function() return mark end }
        return { getBodyVisuals = function() return { size = function() return 1 end, get = function() return visual end } end }
    end
    TEST_BODIES["F_ElfSlender"] = true
    G.check(FK.wearsOwnSkin(human("F_ElfSlender/106")), "a player in one of our bodies is recognised")
    G.check(not FK.wearsOwnSkin(human("F_NoSuchBody/100")) and not FK.wearsOwnSkin(human(nil)), "the game's body and bodies we don't ship are not")
end
local Fc = C.Face
local code = Fc.encode({ face = 5, brows = 0, eyeL = { r = 1, g = 0, b = 0 }, eyeR = { r = 0, g = 0, b = 1 } })
G.same(code, "5.0.ff0000.0000ff.-", "our face packs into a short code")
G.same(Fc.decode(code).eyeR.b, 1, "and unpacks again")
G.check(C.Presets.capture("x").faceKit ~= nil, "saved characters carry our face")
local detailLook = FK.clean({ face = 0, age = 3, freckles = 2, freckleSpread = 1, freckleColour = { r = 0.5, g = 0.3, b = 0.2 }, scarA = 6, lips = 2,
    lipsColour = { r = 0.6, g = 0.1, b = 0.2 }, mark = 9 })
local dp = FK.pieces(detailLook, false, { tone = 2 })
G.same(#dp, 5, "details work without our face: age and its lit edges, freckles, scar and lips")
G.same(dp[1].type, "RVFCreator.RVFFace_Age", "age comes first, under everything")
G.same(dp[1].tint.r, FK.AGE_TINTS[3].r, "age lines are shaded for the skin tone")
G.same(dp[2].texture, 3, "freckle pictures follow amount and spread")
G.same(detailLook.mark, 0, "a mark number past the list is refused")
local code2 = Fc.encode(detailLook)
local back = Fc.decode(code2)
G.check(back and back.scarA == 6 and back.lips == 2 and back.freckleSpread == 1 and math.abs(back.lipsColour.r - 0.6) < 0.01, "details pack into the face code and unpack again")
G.same(Fc.decode("5.0.ff0000.0000ff.-").age, 0, "older face codes still read, with no details")
local wornKit = {}
function desc:getWornItems()
    return { size = function() return #wornKit end, getItemByIndex = function(_, i) return wornKit[i + 1] end,
        remove = function(_, it) for i, w in ipairs(wornKit) do if w == it then table.remove(wornKit, i) return end end end }
end
local realInstance = instanceItem
ImmutableColor = ImmutableColor or { new = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end }
instanceItem = function(t)
    local visual = { setBaseTexture = function() end, setTextureChoice = function() end, setTint = function() end }
    return { type = t, getVisual = function() return visual end, getBodyLocation = function() return t end, getFullType = function() return t end }
end
M.setHeritage(M.heritages()[2])
G.same(C.Sections.ageMax(), 1, "elves only get the first age step")
Fc.setDetail("age", 4)
S:changed()
G.same(Fc.get("age"), 1, "an elf's age is held at the first step")
M.setHeritage(M.heritages()[1])
G.same(C.Sections.ageMax(), #FK.AGES, "humans get every age step")
Fc.reset()
local rightBefore = FK.EYE_COLOURS[2].r
Fc.setEyes({ r = 0.1, g = 0.2, b = 0.3 }, "L")
G.same(Fc.look.eyeL.g, 0.2, "the left eye takes its colour")
G.same(Fc.look.eyeR.r, rightBefore, "the right eye is left alone")
Fc.setEyes({ r = 0.4, g = 0.5, b = 0.6 })
G.same(Fc.look.eyeR.r, 0.4, "both eyes take a colour picked for both")
G.same(Fc.look.eyeL.r, 0.4, "both eyes take a colour picked for both (left)")
Fc.off()
Fc.reset()
instanceItem = realInstance
local coopMain, coopProf = {}, {}
CoopCharacterCreation = { instance = { charCreationMain = coopMain, charCreationProfession = coopProf } }
local savedProf = MainScreen.instance.charCreationProfession
MainScreen.instance.charCreationProfession = coopProf
G.check(C.Model.screens() == coopMain, "after death the in-game creation screens are used")
G.check(C.Model.inGame(), "a respawn counts as in game")
local coopHost = { children = {}, wantKeys = false }
function coopHost:setWantKeyEvents(on) self.wantKeys = on end
local shown = { parent = coopHost, backed = 0 }
function shown:isVisible() return true end
function shown:onKeyRelease(key) if key == Keyboard.KEY_ESCAPE then self.backed = self.backed + 1 end end
local Scr = C.Screen
local keptInstance = Scr.instance
Scr.instance = shown
Scr.takeKeys(coopHost)
G.check(coopHost.wantKeys, "the respawn window asks for key presses")
G.check(coopHost:isKeyConsumed(Keyboard.KEY_ESCAPE), "Esc stays with the creator after a death")
Scr.instance = nil
coopHost.rvfTookKey = nil
function shown:onKeyRelease(key) if key == Keyboard.KEY_ESCAPE then self.backed = self.backed + 1; Scr.instance = nil end end
Scr.instance = shown
coopHost:onKeyRelease(Keyboard.KEY_ESCAPE)
G.same(shown.backed, 1, "Esc reaches the creator after a death")
G.check(coopHost:isKeyConsumed(Keyboard.KEY_ESCAPE), "the Esc that closed the creator does not also open the pause menu")
G.check(not coopHost:isKeyConsumed(Keyboard.KEY_ESCAPE), "and only that one press is held back")
Scr.instance = keptInstance
MainScreen.instance.charCreationProfession = savedProf
G.check(C.Model.screens() == main, "the main menu still uses its own screens")
CoopCharacterCreation = nil
G.check(not C.Model.inGame(), "the main menu is not in game")
local Dr = C.Draw
local realText = getTextManager
getTextManager = function() return { getFontHeight = function(_, f) return ({ S = 19, M = 29, L = 33 })[f] or 19 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
Dr.setSize()
G.same(Dr.FONT_SMALL, UIFont.Small, "a 1080p screen keeps the small text")
G.same(Dr.px(58), 58, "and the sizes as drawn")
G.screenH = 1440
Dr.setSize()
G.same(Dr.FONT_SMALL, UIFont.Medium, "a 1440p screen steps the text up")
G.same(Dr.px(58), 89, "and grows the panels with it")
RVFUI = { Theme = { sizeName = function() return "small" end } }
Dr.setSize()
G.same(Dr.FONT_SMALL, UIFont.Small, "RVF UI's text size setting wins when it is there")
RVFUI = nil
G.screenH = 1080
Dr.setSize()
getTextManager = realText
do
    local function frame() G.drawn = ""; S:prerender(); S:render() end
    S:setView("look")
    S:openTab("look")
    frame()
    local function clickOnFigure(key)
        for i = #S.zones, 1, -1 do
            local z = S.zones[i]
            if z.key == key then
                G.mouseX, G.mouseY = z.x + z.w / 2, z.y + z.h / 2
                S.avatar.onMouseDown(S.avatar, G.mouseX - S.avatar.x, G.mouseY - S.avatar.y)
                return true
            end
        end
    end
    S:setPose("idle")
    S.poseMenu = true
    frame()
    G.check(clickOnFigure("pose:walk"), "the pose menu opens over the figure")
    G.same(S.pose, "walk", "and a click there picks the pose, though the figure gets the click first")
    S.poseMenu, S.lockMenu = true, true
    S.avatar.onMouseDown(S.avatar, 5, 5)
    S.locks = nil
    S.lockMenu = true
    frame()
    clickOnFigure("lock:body")
    G.check(S.locks and S.locks.body, "the same for the menu of what Randomise keeps")
    S.locks, S.lockMenu, S.poseMenu = nil, nil, nil
    G.mouseX, G.mouseY = 1, 1
    S:setPose("idle")

    local listWorn = desc.getWornItems
    desc.getWornItems = function() return wornView end
    local shirt = M.wornAt("TShirt")
    M.setClothing("TShirt", 2)
    local worn = M.wornAt("TShirt")
    local putBack = M.tryClothing("TShirt", 3)
    G.check(M.wornAt("TShirt") ~= worn, "pointing at a piece tries it on")
    putBack()
    G.check(M.wornAt("TShirt") == worn, "and moving away gives back the very piece that was worn")
    desc:setWornItem("TShirt", shirt)
    G.check(Lk.isPaintSlot("SPNCC:Face") and Lk.isPaintSlot("rvfcreator:lips") and not Lk.isPaintSlot("TShirt"), "painted faces are not clothes")
    desc.getWornItems = listWorn

    S:changed()
    local before = #C.History.stack
    local first = M.name()
    for _, typed in ipairs({ "Ro", "Rob", "Robin" }) do
        S.firstBox:setText(typed)
        S.firstBox.onTextChange(S.firstBox)
    end
    G.same(#C.History.stack, before + 1, "typing a name is one step to undo")
    S:history(-1)
    G.same((M.name()), first, "Undo takes the name back")
    S:history(1)
    G.same((M.name()), "Robin", "and Redo brings it again")
    C.Start.choice.mood = "tired"
    M.setHeritage(M.heritages()[2])
    S:changed()
    local steps, people = #C.History.stack, M.heritage().id
    S:resetView()
    G.same(#C.History.stack, steps + 1, "Reset is one step to undo")
    S:history(-1)
    G.check(C.Start.choice.mood == "tired" and M.heritage().id == people, "so one Undo brings everything back")
    S:resetView()

    for _, size in ipairs({ { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 2560, 1440 } }) do
        S.width, S.height = size[1], size[2]
        S:setView("job")
        G.check(S.panes.traits.h >= 2 * Dr.px(49), "at least two rows of traits fit at " .. size[1] .. "x" .. size[2] .. ", " .. S.panes.traits.h .. " px")
    end
    for _, id in ipairs({ "traits", "jobs" }) do
        S.panes[id].search, S.panes[id].ready = "zzzz", nil
        S:rebuild()
        frame()
        G.check(G.drawn:find("Nothing matches zzzz", 1, true) ~= nil, "a search without a hit says so: " .. id)
        S.panes[id].search = ""
    end
    S:setView("look")
    local lines = Dr.wrap("Supercalifragilistic word", Dr.FONT_SMALL, 40)
    for _, l in ipairs(lines) do G.check(Dr.width(Dr.FONT_SMALL, l) <= 40, "a word wider than its box is broken: " .. l) end
    G.same(table.concat(lines), "Supercalifragilisticword", "without losing a letter")
    local head = C.Widgets.header("A heading", "a note that is much too long to stand beside it in so narrow a list")
    G.check(head.measure(120) > head.measure(4000), "a long note goes under its heading, not over it")
    local implantsOn, cost = St.implantsOn, St.implantCost
    St.implantsOn, St.implantCost = function() return true end, function() return St.capacity() + 1 end
    G.same(select(2, M.canPlay()), "implants", "too many implants stop Play")
    St.implantsOn, St.implantCost = implantsOn, cost
end
for _, l in ipairs(G.printed) do if l:find("failed", 1, true) then G.check(false, l) end end
G.same(G.logged("failed"), 0, "nothing failed inside the screen")
G.same(tabsOut, nil, "every page's tabs stay inside the panel")
G.same(G.logged("[RVFCreator] " .. RVFCreator.version .. " loaded, fullCreator="), 1, "the log names the version and the menu setting once")
G.check(G.logged("[RVFCreator] full creator opened") > 0, "the log says when the full creator opens")
G.same(G.logged("[RVFCreator] full creator opened"), G.logged("[RVFCreator] full creator closed"), "and when it closes")
local tries = 0
local broken = { key = "broken", tryOn = function() tries = tries + 1 error("boom") end }
S:startTry(broken)
S:startTry(broken)
G.same(tries, 1, "a try-on that failed is not tried again")
local EP = C.ElfPanel
ISButton = Base:derive("ISButton")
function ISButton.new(cls, x, y, w, h, title, target, onclick)
    local o = Base.new(cls, x, y, w, h); o.title, o.target, o.onclick = title, target, onclick; return o
end
function ISButton:setAnchorLeft() end
function ISButton:setAnchorTop() end
function ISButton:setTooltip(t) self.tooltip = t end
function ISButton:setTitle(t) self.title = t end
function Base:addToUIManager() G.count("uiAdd") end
function Base:removeFromUIManager() G.count("uiRemove") end
function Base:setWantKeyEvents() end
function Base:setAlwaysOnTop() end
G.check(JOYPAD_TEX_SIZE == nil and UI_BORDER_SPACING == nil, "the game keeps its button sizes to itself, so ours can't lean on them")
local realNext = next
next = nil
pr.children = pr.children or {}
pr.resetButton = ISButton:new(1500, 1030, 100, 30, "Reset")
CharacterCreationProfession.create(pr)
local eb = pr.rvfElfButton
G.check(eb ~= nil and eb.parent == pr, "the job screen gets an Elf and implants button")
G.check(eb.x + eb.width <= pr.resetButton.x, "it sits left of Reset, not over it")
CharacterCreationProfession.create(pr)
G.same(pr.rvfElfButton, eb, "only one button, however often the screen is built")
eb.onclick(eb.target, eb)
local panel = EP.instance
G.check(panel ~= nil and #panel.rows > 0, "the button opens the heritage page")
local elf = M.heritages()[3]
for _, r in ipairs(panel.rows) do
    local t = r.hit and r.hit(0, 0, 400)
    if t and t.key == "heritage:" .. elf.id then t.click() end
end
G.same(M.heritage().id, elf.id, "picking a card there sets the heritage trait on the job screen")
CharacterCreationProfession.prerender(pr)
G.same(eb.title, elf.name, "the button shows the heritage picked")
panel.tab = "implants"; panel:rebuild()
G.check(#panel.rows == 1, "a full elf gets the no-implants note")
panel:prerender(); panel:render()
panel.tab = "heritage"; panel:rebuild(); G.mouseX, G.mouseY = 30, 120
panel:prerender(); panel:render()
G.check(G.drawn:find("Points left", 1, true) ~= nil, "the window shows the points left")
G.mouseX, G.mouseY = 0, 0
M.setHeritage(M.heritages()[1])
St.choice.implants = {}
St.toggleImplant("RVFBody.OpticImplant")
local base = pr.pointToSpend + pr.cost + 4
G.same(pr:PointToSpend(), base - 4, "the game's own points count includes implants, so its Next button greys out when over")
CharacterCreationProfession.prerender(pr)
G.check(eb.title:find("+1", 1, true) ~= nil, "the button counts the picked implants")
CharacterCreationProfession.onOptionMouseDown(pr, { internal = "RESETTRAITS" })
G.same(pr:PointToSpend(), base, "Reset traits also clears implants")
St.toggleImplant("RVFBody.OpticImplant")
CharacterCreationProfession.onOptionMouseDown(pr, { internal = "NEXT" })
G.same(EP.instance, nil, "Next closes the window")
sent = {}
St.pending = nil
main.forenameEntry = { getText = function() return "A" end }
CharacterCreationMain.initPlayer = function() G.count("initPlayer") end
EP.installed = nil
EP.install()
CharacterCreationMain.initPlayer(main)
G.same(G.calls["initPlayer"], 1, "the game's own start still runs")
G.check(St.pending and St.pending.kit == nil and #St.pending.implants == 1, "starting the game keeps only the implants, so other creator mods' kits stay theirs")
G.check(table.isempty(St.choice.implants), "and the next character starts with none")
G.fire("OnGameStart")
tick(St.WAIT_TICKS)
G.check(#sent == 1 and sent[1].module == "RVFBody" and sent[1].command == "startImplants", "only the implants are sent, no RVF kit")
St.pending = { kit = {}, implants = {} }
St.commitImplants()
G.check(St.pending.kit ~= nil, "the full creator's own start is not replaced")
St.pending = nil
local rest = CharacterCreationProfession.create
pr.rvfElfButton = nil
ISButton.new = function() error("boom") end
G.check(pcall(rest, pr), "a button that can't be made never stops the game building its main menu")
next = realNext
G.finish()
