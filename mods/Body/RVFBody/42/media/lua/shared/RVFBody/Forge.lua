require "RVFBody/ElvenArms"

local B = RVFBody

B.GRADES = {
    { id = "rough", damage = 0.92, guard = 0.9, wear = 0.75, crit = -3, from = 0 },
    { id = "common", damage = 1.0, guard = 1.0, wear = 1.0, crit = 0, from = 14 },
    { id = "fine", damage = 1.08, guard = 1.1, wear = 1.25, crit = 2, from = 46 },
    { id = "masterwork", damage = 1.16, guard = 1.2, wear = 1.5, crit = 5, from = 72 },
    { id = "heirloom", damage = 1.25, guard = 1.3, wear = 2.0, crit = 8 },
}
B.GRADE_BY_ID = {}
for i, g in ipairs(B.GRADES) do
    g.rank = i
    B.GRADE_BY_ID[g.id] = g
end

B.FORGE_SKILL = {
    RVF_ForgeElvenDagger = 3, RVF_ForgeElvenShortsword = 4, RVF_ForgeElvenGlaive = 4,
    RVF_ForgeElvenLongsword = 5, RVF_ForgeElvenMail = 4,
    RVF_ForgeElvenCuirass = 6, RVF_ForgeElvenHelm = 6, RVF_ForgeElvenPauldron = 5,
    RVF_ForgeElvenVambrace = 5, RVF_ForgeElvenCuisse = 6, RVF_ForgeElvenGreave = 5,
    RVF_ForgeElvenBoots = 4, RVF_ForgeElvenGauntlets = 6, RVF_ForgeElvenGorget = 5,
}
B.ELVEN_WEAPONS = { "ElvenLongsword", "ElvenShortsword", "ElvenDagger", "ElvenGlaive" }
B.ELVEN_CLOTH = { "ElvenMail", "ElvenCloak", "ElvenCloakHood", "ElvenRobe" }
B.ELVEN_PLATE = {
    "ElvenCuirass", "ElvenHelm", "ElvenPauldronLeft", "ElvenPauldronRight", "ElvenVambraceLeft", "ElvenVambraceRight",
    "ElvenCuisseLeft", "ElvenCuisseRight", "ElvenGreaveLeft", "ElvenGreaveRight",
    "ElvenBoots", "ElvenGauntlets", "ElvenGorget",
}
B.LOOK_SUFFIX = { woodelf = "Wood", darkelf = "Dark" }
B.HEIRLOOM_SYLLABLES = {
    first = { "Aer", "Cal", "Ela", "Fae", "Gil", "Ith", "Lor", "Mae", "Nim", "Rin", "Sil", "Tha", "Ula", "Vae" },
    last = { "anor", "dril", "eth", "ion", "iel", "loth", "mir", "nar", "ond", "ras", "thil", "uin", "wen" },
}

local function inLineageList(fullType, list)
    local t = fullType and fullType:match("^RVFBody%.(.+)$")
    if not t then return false end
    for _, w in ipairs(list) do
        if t == w or t == w .. "Wood" or t == w .. "Dark" then return true end
    end
    return false
end

function B.isElvenWeaponType(fullType)
    return inLineageList(fullType, B.ELVEN_WEAPONS)
end

function B.isElvenPlateType(fullType)
    return inLineageList(fullType, B.ELVEN_PLATE)
end

function B.isGradable(item)
    local ft = item and item:getFullType()
    return inLineageList(ft, { "ElvenMail" }) or B.isElvenWeaponType(ft) or B.isElvenPlateType(ft)
end

function B.lookType(fullType, heritage)
    local suffix = B.LOOK_SUFFIX[heritage or ""]
    if not suffix or not (B.isElvenWeaponType(fullType) or B.isElvenPlateType(fullType)
        or inLineageList(fullType, B.ELVEN_CLOTH)) then return fullType end
    return fullType:gsub("Wood$", ""):gsub("Dark$", "") .. suffix
end

function B.gradeScore(margin, lore, fullElf, tools, roll)
    return math.max(0, margin) * 8 + lore * (fullElf and 4 or 2) + tools + roll
end

function B.gradeFor(score)
    local pick = B.GRADES[1]
    for _, g in ipairs(B.GRADES) do
        if g.from and score >= g.from then pick = g end
    end
    return pick
end

function B.heirloomName(r1, r2)
    local S = B.HEIRLOOM_SYLLABLES
    return S.first[r1 % #S.first + 1] .. S.last[r2 % #S.last + 1]
end

local function toolScore(tools)
    if #tools == 0 then return 0 end
    local sum = 0
    for _, t in ipairs(tools) do
        local max = t:getConditionMax()
        sum = sum + (max > 0 and t:getCondition() / max or 1)
    end
    return math.floor(sum / #tools * 10 - 5 + 0.5)
end

local function baseStats(item)
    local md = item:getModData()
    if md.rvfBase then return md.rvfBase end
    local b = { clc = item:getConditionLowerChance() }
    if instanceof(item, "HandWeapon") then
        b.min, b.max, b.crit = item:getMinDamage(), item:getMaxDamage(), item:getCriticalChance()
    else
        b.bite, b.scratch, b.bullet = item:getBiteDefense(), item:getScratchDefense(), item:getBulletDefense()
    end
    md.rvfBase = b
    return b
end

local function gradeName(item, md)
    local name = getText("IGUI_RVFBody_Grade_" .. md.rvfGrade, getItemNameFromFullType(item:getFullType()))
    if md.rvfGiven then name = getText("IGUI_RVFBody_Heirloom_Named", md.rvfGiven, name) end
    return name
end

local function gradeTooltip(item, g)
    local warns = B.isElvenWeaponType(item:getFullType()) and g.rank >= B.GRADE_BY_ID.fine.rank
    return "Tooltip_RVFBody_" .. (warns and "Blade_" or "Grade_") .. g.id
end

local function gradeTargets(item, g)
    local b = baseStats(item)
    local t = { clc = math.max(1, math.floor(b.clc * g.wear + 0.5)) }
    if instanceof(item, "HandWeapon") then
        t.min, t.max, t.crit = b.min * g.damage, b.max * g.damage, math.max(0, b.crit + g.crit)
    else
        t.bite = math.min(100, b.bite * g.guard)
        t.scratch = math.min(100, b.scratch * g.guard)
        t.bullet = math.min(100, b.bullet * g.guard)
    end
    return t
end

local function near(a, b) return math.abs(a - b) < 0.001 end

local function hasStats(item, t)
    if item:getConditionLowerChance() ~= t.clc then return false end
    if t.min then
        return near(item:getMinDamage(), t.min) and near(item:getMaxDamage(), t.max) and near(item:getCriticalChance(), t.crit)
    end
    return near(item:getBiteDefense(), t.bite) and near(item:getScratchDefense(), t.scratch) and near(item:getBulletDefense(), t.bullet)
end

-- An item loaded again comes back with its script's stats under the same id, so the grade is checked against the live stats
function B.applyGrade(item, force)
    local md = item:getModData()
    local g = B.GRADE_BY_ID[md.rvfGrade or ""]
    if not g then return false end
    md.Tooltip = gradeTooltip(item, g)
    local t = gradeTargets(item, g)
    if not force and hasStats(item, t) then return false end
    if not item:isCustomName() then
        item:setName(gradeName(item, md))
        item:setCustomName(true)
    end
    item:setConditionLowerChance(t.clc)
    if t.min then
        item:setMinDamage(t.min)
        item:setMaxDamage(t.max)
        item:setCriticalChance(t.crit)
    else
        item:setBiteDefense(t.bite)
        item:setScratchDefense(t.scratch)
        item:setBulletDefense(t.bullet)
    end
    return true
end

function B.setGrade(item, gradeId, maker, given)
    local md = item:getModData()
    baseStats(item)
    md.rvfGrade = gradeId
    md.rvfMaker = maker or md.rvfMaker
    md.rvfGiven = given or md.rvfGiven
    item:setName(gradeName(item, md))
    item:setCustomName(true)
    B.applyGrade(item, true)
end

function B.ensureGrades(container)
    if not container then return end
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        if B.isGradable(it) then
            B.applyGrade(it)
        elseif instanceof(it, "InventoryContainer") then
            B.ensureGrades(it:getInventory())
        end
    end
end

local function makerName(character)
    local d = character and character:getDescriptor()
    if not d then return nil end
    return d:getForename() .. " " .. d:getSurname()
end

local function smithRecord(character)
    if B.Server and B.Server.record and character then return B.Server.record(character) end
    return nil
end

local function forgeRoll(data, character, rec)
    local recipe = data:getRecipe()
    local need = B.FORGE_SKILL[recipe and recipe:getName() or ""] or 0
    local margin = character:getPerkLevel(Perks.Blacksmith) - need
    local h = rec and B.heritages[rec.heritage]
    local lore = rec and rec.genes and rec.genes.level or 0
    local tools = {}
    local kept = data:getAllKeepInputItems()
    for i = 0, kept:size() - 1 do table.insert(tools, kept:get(i)) end
    return B.gradeScore(margin, lore, h and h.noImplants, toolScore(tools), ZombRand(40))
end

local function replaceInContainer(old, newType)
    local container = old:getContainer()
    local fresh = container and instanceItem(newType)
    if not fresh then return nil end
    container:Remove(old)
    sendRemoveItemFromContainer(container, old)
    return fresh, container
end

-- With no room the game drops the new piece at the crafter's feet before calling us
local function takeFromFloor(old, newType)
    local wi = old:getWorldItem()
    local square = wi and wi:getSquare()
    local fresh = square and instanceItem(newType)
    if not fresh then return nil end
    square:transmitRemoveItemFromSquare(wi)
    return fresh, square
end

local function dropAtFeet(character, square, item)
    local x, y, z = character:getX(), character:getY(), character:getZ()
    square:AddWorldInventoryItem(item, x - math.floor(x), y - math.floor(y), z - math.floor(z))
end

function B.onElvenForge(data, character)
    character = character or data:getCharacter()
    local created = data:getAllCreatedItems()
    local rec = smithRecord(character)
    for i = 0, created:size() - 1 do
        local item = created:get(i)
        local grade = character and B.gradeFor(forgeRoll(data, character, rec)) or B.GRADE_BY_ID.common
        local wanted = B.lookType(item:getFullType(), rec and rec.heritage)
        local fresh, container, square = nil, nil, nil
        if character and item:getWorldItem() then
            fresh, square = takeFromFloor(item, wanted)
        elseif wanted ~= item:getFullType() or isServer() then
            fresh, container = replaceInContainer(item, wanted)
        end
        local target = fresh or item
        B.setGrade(target, grade.id, makerName(character))
        if square then
            dropAtFeet(character, square, target)
        elseif container then
            container:AddItem(target)
            sendAddItemToContainer(container, target)
        elseif isServer() then
            syncItemFields(character, target)
            if instanceof(target, "HandWeapon") then syncHandWeaponFields(character, target) end
        end
    end
end

function B.onElvenSew(data, character)
    character = character or data:getCharacter()
    local rec = smithRecord(character)
    local created = data:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        local item = created:get(i)
        local wanted = B.lookType(item:getFullType(), rec and rec.heritage)
        if wanted ~= item:getFullType() then
            local fresh, container, square = nil, nil, nil
            if character and item:getWorldItem() then
                fresh, square = takeFromFloor(item, wanted)
            else
                fresh, container = replaceInContainer(item, wanted)
            end
            if square then
                dropAtFeet(character, square, fresh)
            elseif fresh then
                container:AddItem(fresh)
                sendAddItemToContainer(container, fresh)
            end
        end
    end
end

function B.isMasterworkPiece(item)
    if not B.isGradable(item) then return true end
    local md = item:getModData()
    return md.rvfGrade == "masterwork" and not md.rvfGiven
end

function B.onTemperHeirloom(data, character)
    character = character or data:getCharacter()
    local kept = data:getAllKeepInputItems()
    for i = 0, kept:size() - 1 do
        local item = kept:get(i)
        if B.isGradable(item) and item:getModData().rvfGrade == "masterwork" then
            B.setGrade(item, "heirloom", makerName(character), B.heirloomName(ZombRand(1000), ZombRand(1000)))
            if isServer() and character then
                syncItemFields(character, item)
                if instanceof(item, "HandWeapon") then syncHandWeaponFields(character, item) end
            end
        end
    end
end

local function ensurePlayer(player)
    if player then B.ensureGrades(player:getInventory()) end
end

Events.OnCreatePlayer.Add(function(_, player) ensurePlayer(player) end)
Events.OnClothingUpdated.Add(ensurePlayer)
Events.OnEquipPrimary.Add(function(character, item)
    if item and B.isGradable(item) then B.applyGrade(item) end
end)
Events.EveryTenMinutes.Add(function()
    if isClient() then
        ensurePlayer(getPlayer())
    elseif B.Server then
        for _, p in ipairs(B.Server.players()) do ensurePlayer(p) end
    end
end)
