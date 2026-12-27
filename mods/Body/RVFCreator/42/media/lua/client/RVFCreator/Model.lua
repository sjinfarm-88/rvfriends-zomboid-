require "RVFCreator/Core"
require "RVFCreator/Hair"

local C = RVFCreator
local M = {}
C.Model = M

local function screens()
    local ms = MainScreen.instance
    local coop = CoopCharacterCreation and CoopCharacterCreation.instance
    if coop and ms.charCreationProfession == coop.charCreationProfession then
        return coop.charCreationMain, coop.charCreationProfession, ms.desc
    end
    return ms.charCreationMain, ms.charCreationProfession, ms.desc
end
M.screens = screens

function M.inGame()
    local coop = CoopCharacterCreation and CoopCharacterCreation.instance
    return coop ~= nil and MainScreen.instance.charCreationProfession == coop.charCreationProfession
end

local function allowed(def)
    return not (isClient() and def:isDisabledInMultiplayer())
end

local function items(list)
    local out = {}
    for _, row in ipairs(list and list.items or {}) do table.insert(out, row.item) end
    return out
end

local function bodyApi()
    return RVFBody and RVFBody.lineages and RVFBody or nil
end

function M.heritages()
    local api = bodyApi()
    if not api then return {} end
    local out = {}
    for _, h in ipairs(api.lineages()) do
        local def = h.trait and CharacterTraitDefinition.getCharacterTraitDefinition(api.trait(h.trait)) or nil
        if h.id == "human" or def then
            table.insert(out, { id = h.id, def = def, cost = h.cost or 0, implants = h.implants ~= false,
                name = C.text(h.nameKey, h.id), born = h.bornKey and C.text(h.bornKey) or nil,
                drawback = h.drawbackKey and C.text(h.drawbackKey) or nil, paths = h.paths or {}, maxLevel = h.maxLevel })
        end
    end
    return out
end

local heritageDefs
local function isHeritage(def)
    if not heritageDefs then
        heritageDefs = {}
        for _, h in ipairs(M.heritages()) do
            if h.def then heritageDefs[h.def:getType()] = h end
        end
    end
    return heritageDefs[def:getType()]
end
M.isHeritage = isHeritage

function M.selectedTraits()
    local _, prof = screens()
    return items(prof.listboxTraitSelected)
end

function M.hasTrait(def)
    for _, t in ipairs(M.selectedTraits()) do
        if t == def then return true end
    end
    return false
end

function M.heritage()
    if M.previewing then return M.previewing end
    for _, t in ipairs(M.selectedTraits()) do
        local h = isHeritage(t)
        if h then return h end
    end
    for _, h in ipairs(M.heritages()) do
        if h.id == "human" then return h end
    end
end

local function indexOf(prof, def)
    for i, row in ipairs(prof.listboxTraitSelected.items) do
        if row.item == def then return i end
    end
end

function M.isGranted(def)
    local _, prof = screens()
    if prof.freeTraits and prof.freeTraits:contains(def:getLabel()) then return true end
    for _, t in ipairs(M.selectedTraits()) do
        local ok, granted = pcall(function() return t:getGrantedTraits() end)
        if ok and granted and t ~= def then
            for i = 0, granted:size() - 1 do
                if granted:get(i) == def:getType() then return true end
            end
        end
    end
    return false
end

local function offeredClothes()
    local out = {}
    for _, combo in pairs(screens().clothingCombo or {}) do
        for i = 1, #combo.options do
            local fullType = combo:getOptionData(i)
            if fullType then out[fullType] = true end
        end
    end
    return out
end

local function refreshClothes()
    local main = screens()
    if M.allClothes() then return end
    local before = offeredClothes()
    main:initClothing()
    local after = offeredClothes()
    M.without(function(_, item) return before[item:getFullType()] and not after[item:getFullType()] end)
end

local function givesClothes(def)
    return TraitClothingSelectionDefinitions ~= nil and TraitClothingSelectionDefinitions[def:getType()] ~= nil
end

function M.removeTrait(def, force)
    local _, prof = screens()
    local i = indexOf(prof, def)
    if not i or def:isFree() then return false end
    if not force and M.isGranted(def) then return false end
    prof:removeTrait(i)
    prof:checkXPBoost()
    if givesClothes(def) then refreshClothes() end
    return true
end

function M.clashes(def)
    local out = {}
    for _, t in ipairs(M.selectedTraits()) do
        if t ~= def and (def:isMutuallyExclusive(t) or t:isMutuallyExclusive(def)) then table.insert(out, t) end
    end
    return out
end

function M.addTrait(def, replaceClashes)
    local _, prof = screens()
    if M.hasTrait(def) then return true end
    local clashes = M.clashes(def)
    if #clashes > 0 then
        if not replaceClashes then return false, clashes end
        for _, t in ipairs(clashes) do
            if t:isFree() or isHeritage(t) or M.isGranted(t) then return false, { t } end
        end
        for _, t in ipairs(clashes) do M.removeTrait(t) end
    end
    if not prof:isTraitEnabled(def) or not allowed(def) then return false end
    prof:addTrait(def)
    prof:checkXPBoost()
    if givesClothes(def) then refreshClothes() end
    return true
end

function M.setHeritage(h)
    local current = M.heritage()
    if current and current.def == h.def then return true end
    if current and current.def then M.removeTrait(current.def, true) end
    if not h.def then return true end
    return M.addTrait(h.def, true)
end

local searchCache = {}

function M.searchText(def)
    local key = tostring(def)
    if searchCache[key] then return searchCache[key] end
    local parts = {}
    for _, getter in ipairs({ "getUIName", "getLabel", "getDescription" }) do
        local ok, text = pcall(function() return def[getter](def) end)
        if ok and text then table.insert(parts, (tostring(text):gsub("<[^>]*>", " "))) end
    end
    for _, b in ipairs(M.boosts(def)) do table.insert(parts, b.name) end
    local okR, recipes = pcall(function() return def:getGrantedRecipes() end)
    if okR and recipes then
        for i = 0, recipes:size() - 1 do table.insert(parts, getRecipeDisplayName and getRecipeDisplayName(recipes:get(i)) or recipes:get(i)) end
    end
    local text = string.lower(table.concat(parts, " "))
    searchCache[key] = text
    return text
end

function M.traits(positive, search)
    local _, prof = screens()
    local out = {}
    local all = CharacterTraitDefinition.getTraits()
    local needle = search and search ~= "" and string.lower(search) or nil
    for i = 0, all:size() - 1 do
        local def = all:get(i)
        local cost = def:getCost()
        if def:getLabel() and not def:isFree() and cost ~= 0 and (cost > 0) == positive and prof:isTraitEnabled(def) and allowed(def) and not isHeritage(def)
            and not (M.hasTrait(def) and M.isGranted(def)) then
            if not needle or string.find(M.searchText(def), needle, 1, true) then
                table.insert(out, { def = def, picked = M.hasTrait(def), blocked = #M.clashes(def) > 0 })
            end
        end
    end
    table.sort(out, function(a, b)
        if a.def:getCost() ~= b.def:getCost() then
            if positive then return a.def:getCost() > b.def:getCost() end
            return a.def:getCost() < b.def:getCost()
        end
        return a.def:getLabel() < b.def:getLabel()
    end)
    return out
end

function M.professions(search)
    local out = {}
    local all = CharacterProfessionDefinition.getProfessions()
    local needle = search and search ~= "" and string.lower(search) or nil
    for i = 0, all:size() - 1 do
        local def = all:get(i)
        if def:getUIName() and (not needle or string.find(M.searchText(def), needle, 1, true)) then table.insert(out, def) end
    end
    table.sort(out, function(a, b)
        local ua, ub = a:getType() == CharacterProfession.UNEMPLOYED, b:getType() == CharacterProfession.UNEMPLOYED
        if ua ~= ub then return ua end
        return a:getUIName() < b:getUIName()
    end)
    return out
end

function M.profession()
    local _, prof = screens()
    return prof.profession
end

function M.setProfession(def)
    local _, prof = screens()
    prof:onSelectProf(def)
    refreshClothes()
    for i, row in ipairs(prof.listboxProf and prof.listboxProf.items or {}) do
        if row.item == def then prof.listboxProf.selected = i end
    end
end

function M.points()
    local _, prof = screens()
    return prof:PointToSpend()
end

function M.skills()
    local _, prof = screens()
    local out = {}
    for _, row in ipairs(prof.listboxXpBoost and prof.listboxXpBoost.items or {}) do
        table.insert(out, { name = row.text, level = row.item.level })
    end
    return out
end

function M.boosts(def)
    local out = {}
    local ok, map = pcall(function() return transformIntoKahluaTable(def:getXpBoosts()) end)
    if not ok or not map then return out end
    for perk, level in pairs(map) do
        local n = type(level) == "number" and level or level:intValue()
        table.insert(out, { name = PerkFactory.getPerkName(perk) or tostring(perk), level = n })
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function M.skillLevel(name)
    for _, s in ipairs(M.skills()) do
        if s.name == name then return s.level end
    end
    return 0
end

local icons = {}

function M.itemIcon(fullType)
    if not fullType then return nil end
    if icons[fullType] == nil then
        icons[fullType] = false
        local ok, tex = pcall(function() return getScriptManager():FindItem(fullType):getNormalTexture() end)
        if ok and tex then icons[fullType] = tex end
    end
    return icons[fullType] or nil
end

function M.name()
    local main = screens()
    return main.forenameEntry:getText(), main.surnameEntry:getText()
end

function M.setName(first, last)
    local main, _, desc = screens()
    if first then main.forenameEntry:setText(first); desc:setForename(first) end
    if last then main.surnameEntry:setText(last); desc:setSurname(last) end
end

function M.isFemale()
    local _, _, desc = screens()
    return desc:isFemale()
end

function M.setFemale(female)
    local main = screens()
    if M.isFemale() == female then return end
    main.genderCombo.selected = female and 1 or 2
    main:onGenderSelected(main.genderCombo)
    if not C.Hair.valid(female, M.hair()) then
        local styles = C.Hair.list(female, C.Body and C.Body.id())
        M.setHair(styles[2] or styles[1] or "")
    end
end

function M.skinColors()
    local main = screens()
    return main.skinColors or {}
end

function M.skinIndex()
    local _, _, desc = screens()
    return desc:getHumanVisual():getSkinTextureIndex() + 1
end

function M.setSkin(index)
    local main = screens()
    local color = main.skinColors[index]
    if not color then return end
    main.colorPickerSkin.index = index
    main:onSkinColorPicked(color, true)
end

local function styleLabel(id, prefix, none)
    if id == "" then return C.text(none) end
    return C.text(prefix .. id, id)
end

function M.hairStyles()
    local out = {}
    for _, id in ipairs(C.Hair.list(M.isFemale(), C.Body and C.Body.id())) do
        table.insert(out, { id = id, label = styleLabel(id, "IGUI_Hair_", "IGUI_Hair_Bald") })
    end
    return out
end

function M.beardStyles()
    if M.isFemale() then return {} end
    local out = {}
    local styles = getAllBeardStyles()
    for i = 0, styles:size() - 1 do
        local id = styles:get(i)
        table.insert(out, { id = id, label = styleLabel(id, "IGUI_Beard_", "IGUI_Beard_None") })
    end
    return out
end

local function pickInCombo(combo, id, handler)
    local main = screens()
    if not combo then return false end
    for i = 1, #combo.options do
        if combo:getOptionData(i) == id then
            combo.selected = i
            handler(main, combo)
            return true
        end
    end
    return false
end

function M.hair()
    local _, _, desc = screens()
    return desc:getHumanVisual():getHairModel() or ""
end

function M.beard()
    local _, _, desc = screens()
    return desc:getHumanVisual():getBeardModel() or ""
end

function M.setHair(id)
    local main, _, desc = screens()
    if not pickInCombo(main.hairTypeCombo, id, main.onHairTypeSelected) then
        desc:getHumanVisual():setHairModel(id)
    end
end

function M.setBeard(id)
    local main, _, desc = screens()
    if not pickInCombo(main.beardTypeCombo, id, main.onBeardTypeSelected) then
        desc:getHumanVisual():setBeardModel(id)
    end
end

function M.hairColors()
    local _, _, desc = screens()
    local out = {}
    local list = desc:getCommonHairColor()
    for i = 0, list:size() - 1 do
        local c = list:get(i)
        table.insert(out, { r = c:getRedFloat(), g = c:getGreenFloat(), b = c:getBlueFloat() })
    end
    return out
end

function M.hairColor()
    local _, _, desc = screens()
    local c = desc:getHumanVisual():getHairColor()
    return c and { r = c:getRedFloat(), g = c:getGreenFloat(), b = c:getBlueFloat() } or nil
end

function M.setHairColor(color)
    local main = screens()
    main:onHairColorPicked(color, true)
end

local function tick(box, handler, value)
    local main = screens()
    if box then box:setSelected(1, value) end
    handler(main, 1, value)
end

function M.looks()
    local _, _, desc = screens()
    local hv = desc:getHumanVisual()
    local female = desc:isFemale()
    return {
        chestHair = not female and hv:getBodyHairIndex() == 0,
        hairStubble = hv:hasBodyVisualFromItemType(female and "Base.F_Hair_Stubble" or "Base.M_Hair_Stubble"),
        beardStubble = not female and hv:hasBodyVisualFromItemType("Base.M_Beard_Stubble"),
    }
end

function M.setLook(key, value)
    local main = screens()
    if key == "chestHair" then tick(main.chestHairTickBox, main.onChestHairSelected, value)
    elseif key == "hairStubble" then tick(main.hairStubbleTickBox, main.onShavedHairSelected, value)
    elseif key == "beardStubble" then tick(main.beardStubbleTickBox, main.onBeardStubbleSelected, value) end
end

function M.voices()
    local main = screens()
    local out = {}
    local combo = main.voiceTypeCombo
    for i = 1, #(combo and combo.options or {}) do
        table.insert(out, { index = i, label = combo.options[i].text })
    end
    return out
end

function M.voice()
    local main = screens()
    return main.voiceTypeCombo.selected, main.voicePitchSlider:getCurrentValue()
end

function M.setVoice(index, pitch)
    local main = screens()
    if index then main.voiceTypeCombo.selected = index end
    if pitch then main.voicePitchSlider:setCurrentValue(pitch, true) end
    main:onVoiceTypeSelected()
end

function M.playVoice()
    local main = screens()
    main:onOptionMouseDown({ internal = "PLAYDEMOVOICE" })
end

function M.randomLook()
    local main = screens()
    main:onRandomCharacter()
end

local function wear(list)
    local _, _, desc = screens()
    local worn = desc:getWornItems()
    worn:clear()
    for _, it in ipairs(list) do desc:setWornItem(it.loc, it.item) end
end

local function wornNow()
    local _, _, desc = screens()
    local worn, list = desc:getWornItems(), {}
    for i = 0, worn:size() - 1 do
        local w = worn:get(i)
        table.insert(list, { loc = w:getLocation(), item = w:getItem() })
    end
    return list
end

local function keepingFacePaint(change)
    local before = wornNow()
    change()
    local _, _, desc = screens()
    for _, w in ipairs(before) do
        if C.Wear.isFacePaint(w.loc, w.item) then desc:setWornItem(w.loc, w.item) end
    end
end

local function location(loc)
    return ItemBodyLocation.get(ResourceLocation.of(loc))
end

function M.wornAt(loc)
    local _, _, desc = screens()
    return desc:getWornItem(location(loc))
end

local SLOT_WORDS = {
    { "openroll", "open, sleeves rolled" }, { "^jacket roll$", "jacket, sleeves rolled" }, { "cloakhood", "cloak hood" },
    { "legharness", "leg harness" }, { "harnessover", "harness over" }, { "harnessunder", "harness under" }, { "duffellow", "duffel low" },
    { "^sling(%l+)$", "sling %1" }, { "^xl(%l+)$", "XL %1" }, { "^nvg$", "night vision" }, { "^backquiverlook$", "back quiver look" }, { "^backquiver$", "back quiver" },
    { "^armorshell(%l*)$", "armor shell %1" }, { " l([al][re][mg])$", " left %1" }, { " r([al][re][mg])$", " right %1" }, { " helm$", " helmet" },
    { "chefapron", "chef apron" }, { " prost ", " prosthesis " }, { " l$", " left" }, { " r$", " right" }, { "%s+$", "" },
}

function M.slotLabel(loc)
    local text = C.text("UI_ClothingType_" .. tostring(loc), "")
    if text ~= "" and text ~= "UI_ClothingType_" .. tostring(loc) then return text end
    local space, name = tostring(loc):match("^([%w_]+):(.*)$")
    name = name or tostring(loc)
    name = name:gsub("(%l)(%u)", "%1 %2"):gsub("(%u%u)(%u%l)", "%1 %2"):gsub("(%a)(%d)", "%1 %2"):gsub("_", " "):lower()
    if space and space:lower() ~= "base" then
        local first, rest = name:match("^(%l%l+) (.+)$")
        if first and space:lower():sub(1, #first) == first then name = rest end
        name = name:gsub("^tw(%l%l%l)", "%1")
    end
    for _, w in ipairs(SLOT_WORDS) do name = name:gsub(w[1], w[2]) end
    if space and space:lower() == "rvfbody" then name = "elven " .. name end
    return (name:gsub("^%l", string.upper))
end

local function tellApart(slots)
    local seen = {}
    for _, s in ipairs(slots) do
        local key = s.label:lower()
        seen[key] = (seen[key] or 0) + 1
        if seen[key] > 1 then s.label = s.label .. " " .. seen[key] end
    end
    return slots
end

function M.clothingSlots()
    local main = screens()
    local out = {}
    for loc, combo in pairs(main.clothingCombo or {}) do
        if not C.Looks.isPaintSlot(loc) and #combo.options > 1 and #M.clothingChoices(loc) > 1 then
            local item = M.wornAt(loc)
            table.insert(out, { loc = loc, label = M.slotLabel(loc), current = item and item:getDisplayName() or nil,
                icon = item and M.itemIcon(item:getFullType()) or nil })
        end
    end
    table.sort(out, function(a, b)
        if a.label ~= b.label then return a.label < b.label end
        return tostring(a.loc) < tostring(b.loc)
    end)
    return tellApart(out)
end

function M.allClothes()
    local main = screens()
    return not main.shouldShowAllOutfits or main:shouldShowAllOutfits() == true
end

function M.clothingChoices(loc)
    local main = screens()
    local combo = main.clothingCombo and main.clothingCombo[loc]
    local out = {}
    if not combo then return out end
    local worn = M.wornAt(loc)
    local wornType = worn and worn:getFullType()
    for i = 1, #combo.options do
        local data = combo:getOptionData(i)
        if data == nil or data == wornType or M.offerable(data) then
            table.insert(out, { index = i, label = combo.options[i].text, type = data, picked = data == wornType or (data == nil and worn == nil),
                icon = M.itemIcon(data) })
        end
    end
    return out
end

local offerCache = {}

function M.offerable(fullType)
    if offerCache[fullType] ~= nil then return offerCache[fullType] end
    local ok, script = pcall(function() return getScriptManager():FindItem(fullType) end)
    local yes = true
    if ok and script then
        local okH, hidden = pcall(function() return script:isHidden() end)
        local okO, obsolete = pcall(function() return script:getObsolete() end)
        yes = not ((okH and hidden) or (okO and obsolete))
    end
    offerCache[fullType] = yes
    return yes
end

function M.clothingIndex(loc)
    for _, c in ipairs(M.clothingChoices(loc)) do
        if c.picked then return c.index end
    end
    return 1
end

function M.setClothing(loc, index)
    local main = screens()
    local combo = main.clothingCombo[loc]
    combo.selected = index
    main:onClothingComboSelected(combo, loc)
end

function M.tryClothing(loc, index)
    local main = screens()
    local combo = main.clothingCombo[loc]
    local before, selected = wornNow(), combo.selected
    M.setClothing(loc, index)
    return function()
        wear(before)
        combo.selected = selected
        main:disableBtn()
    end
end

function M.itemStats(fullType)
    local ok, script = pcall(function() return getScriptManager():FindItem(fullType) end)
    if not ok or not script then return nil end
    local stats = {}
    pcall(function() stats.warmth = script:getInsulation() end)
    pcall(function() stats.weight = script:getActualWeight() end)
    return stats
end

function M.decals(loc)
    local item = M.wornAt(loc)
    if not item then return {} end
    local clothing = item:getClothingItem()
    if not clothing or not clothing:getDecalGroup() then return {} end
    local current = item:getVisual():getDecal(clothing)
    local out = {}
    local names = getAllDecalNamesForItem(item)
    for i = 0, names:size() - 1 do
        local name = names:get(i)
        table.insert(out, { name = name, picked = name == current })
    end
    return out
end

function M.setDecal(loc, name)
    local item = M.wornAt(loc)
    if item and name then item:getVisual():setDecal(name) end
end

local outfitCache = {}

function M.outfitContents(name)
    local female = M.isFemale()
    local key = (female and "F:" or "M:") .. name
    if outfitCache[key] then return outfitCache[key] end
    local out = {}
    local ok, err = pcall(function()
        local scratch = SurvivorFactory.CreateSurvivor(SurvivorType.Neutral, female)
        scratch:dressInNamedOutfit(name)
        local worn = scratch:getWornItems()
        for i = 0, worn:size() - 1 do
            local item = worn:getItemByIndex(i)
            if item then table.insert(out, { type = item:getFullType(), label = item:getDisplayName(), item = item, loc = worn:get(i):getLocation() }) end
        end
    end)
    if not ok then C.log("outfit contents failed: " .. tostring(err)) end
    outfitCache[key] = out
    return out
end

function M.without(off)
    local _, _, desc = screens()
    local gone = {}
    for _, w in ipairs(wornNow()) do
        if off(w.loc, w.item) then
            table.insert(gone, w)
            desc:getWornItems():remove(w.item)
        end
    end
    return function()
        for _, w in ipairs(gone) do desc:setWornItem(w.loc, w.item) end
    end
end

function M.tryOutfit(name, keep)
    local before = wornNow()
    wear(M.outfitContents(name))
    local _, _, desc = screens()
    for _, w in ipairs(before) do
        if keep(w.loc, w.item) then desc:setWornItem(w.loc, w.item) end
    end
    return function() wear(before) end
end

function M.canTint(loc)
    local item = M.wornAt(loc)
    return item ~= nil and item:getClothingItem():getAllowRandomTint()
end

function M.setTint(loc, color)
    local main = screens()
    main:onClothingColorPicked(color, true, loc)
end

function M.textureChoices(loc)
    local item = M.wornAt(loc)
    if not item then return 0, 0 end
    local ci = item:getClothingItem()
    local choices = ci:hasModel() and ci:getTextureChoices() or ci:getBaseTextures()
    local current = ci:hasModel() and item:getVisual():getTextureChoice() or item:getVisual():getBaseTexture()
    return choices and choices:size() or 0, current
end

function M.setTexture(loc, index)
    local main = screens()
    local combo = main.clothingTextureCombo and main.clothingTextureCombo[loc]
    if combo and #combo.options >= index + 1 then
        combo.selected = index + 1
        main:onClothingTextureComboSelected(combo, loc)
        return
    end
    local item = M.wornAt(loc)
    if not item then return end
    if item:getClothingItem():hasModel() then item:getVisual():setTextureChoice(index) else item:getVisual():setBaseTexture(index) end
end

M.OUTFITS = {
    "Generic01", "Generic02", "Generic03", "Generic04", "Generic05", "Survivalist", "Survivalist02", "Survivalist03",
    "Camper", "Hunter", "Backpacker", "Farmer", "Mechanic", "ConstructionWorker", "Woodcut", "Trucker", "Biker",
    "OfficeWorker", "Teacher", "Student", "Doctor", "Nurse", "Chef", "Police", "Fireman", "Ranger", "ArmyCamoGreen",
    "Veteran", "Fisherman", "Cyclist", "Tourist", "Classy", "Punk", "Rocker", "Goth", "Redneck",
}

function M.namedOutfits()
    local out = {}
    local byName = {}
    for _, o in ipairs(M.outfits()) do byName[o.label] = o.index end
    for _, name in ipairs(M.OUTFITS) do
        if byName[name] then
            table.insert(out, { index = byName[name], id = name, label = C.text("UI_RVFCreator_outfit_" .. name, name) })
        end
    end
    return out
end

function M.outfits()
    local main = screens()
    local out = {}
    local combo = main.outfitCombo
    for i = 1, #(combo and combo.options or {}) do
        table.insert(out, { index = i, label = combo.options[i].text })
    end
    return out
end

function M.setOutfit(index)
    local main = screens()
    local name = main.outfitCombo:getOptionData(index)
    main.outfitCombo.selected = index
    local pieces = name and M.outfitContents(name) or {}
    keepingFacePaint(function()
        main:onOutfitSelected(main.outfitCombo)
        if #pieces > 0 then wear(pieces) end
    end)
    if #pieces == 0 then return end
    main:disableBtn()
    outfitCache[(M.isFemale() and "F:" or "M:") .. name] = nil
end

function M.randomOutfit()
    local main = screens()
    keepingFacePaint(function() main:onRandomizeOutfitClicked() end)
end

function M.canPlay()
    if M.points() < 0 then return false, "points" end
    if C.Start.implantsOn() and C.Start.implantCost() > C.Start.capacity() then return false, "implants" end
    return true
end

function M.back()
    local _, prof = screens()
    prof:onOptionMouseDown({ internal = "BACK" })
end

function M.play()
    local main = screens()
    main:onOptionMouseDown({ internal = "NEXT" })
end

function M.prepare()
    local main = screens()
    C.opening = true
    -- Forced by the game: without this its clothes lists stay empty until the sex is changed.
    CharacterCreationMain.forceUpdateCombo = true
    local ok, err = pcall(main.setVisible, main, true)
    C.opening = false
    ISPanelJoypad.setVisible(main, false)
    heritageDefs = nil
    if not ok then error(err) end
end

return M
