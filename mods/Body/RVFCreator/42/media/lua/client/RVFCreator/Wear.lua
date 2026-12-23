require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Widgets"
require "RVFCreator/Chart"
require "RVFCreator/Sections"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local W = C.Widgets
local S = C.Sections
local col = C.color
local T = C.text
local sz = D.px
local Wear = {}
C.Wear = Wear

Wear.LEFT = {
    { id = "head", label = "Head", camera = "face", parts = { 8 }, ghost = "Base.Hat_Cowboy" },
    { id = "eyes", label = "Eyes", camera = "face", parts = { 8 }, ghost = "Base.Glasses" },
    { id = "face", label = "Face", camera = "face", parts = { 8 }, ghost = "Base.Hat_DustMask" },
    { id = "neck", label = "Neck", camera = "face", parts = { 9 }, ghost = "Base.Scarf_White" },
    { id = "shoulders", label = "Shoulders", camera = "torso", parts = { 4, 5 }, ghost = "Base.Shoulderpads_Football" },
    { id = "torso", label = "Torso", camera = "torso", parts = { 6 }, ghost = "Base.Jacket_Black" },
    { id = "arms", label = "Arms", camera = "torso", parts = { 2, 3 }, ghost = "Base.Vambrace_Left" },
    { id = "hands", label = "Hands", camera = "torso", parts = { 0, 1 }, ghost = "Base.Gloves_LeatherGloves" },
    { id = "wrists", label = "Wrists", camera = "torso", parts = { 2, 3 }, ghost = "Base.WristWatch_Left_ClassicBrown" },
}
Wear.RIGHT = {
    { id = "back", label = "Back", camera = "torso", parts = { 6 }, ghost = "Base.Bag_Schoolbag" },
    { id = "shirt", label = "Shirt", camera = "torso", parts = { 6, 7 }, ghost = "Base.Tshirt_WhiteTINT" },
    { id = "vest", label = "Vest", camera = "torso", parts = { 6, 7 }, ghost = "Base.Vest_BulletPolice" },
    { id = "body", label = "Full body", camera = "full", parts = { 6, 7, 10 }, ghost = "Base.Boilersuit" },
    { id = "waist", label = "Waist", camera = "torso", parts = { 7 }, ghost = "Base.Belt2" },
    { id = "under", label = "Underwear", camera = "legs", parts = { 10 }, ghost = "Base.Briefs_White" },
    { id = "legs", label = "Legs", camera = "legs", parts = { 11, 12 }, ghost = "Base.Trousers_Denim" },
    { id = "shins", label = "Shins", camera = "legs", parts = { 13, 14 }, ghost = "Base.GreaveBodyArmour_Left" },
    { id = "feet", label = "Feet", camera = "feet", parts = { 15, 16 }, ghost = "Base.Shoes_Black" },
}
Wear.OTHER = { id = "other", label = "Other", camera = "full", parts = {} }

-- The first word found in a slot's name decides where it goes
Wear.WORDS = {
    { "under", "underwear", "bra", "brief", "panties", "codpiece", "legs1", "stocking", "tights", "garter" },
    { "face", "makeup", "make_up", "mask", "nose" },
    { "eyes", "eyes", "glasses", "lefteye", "righteye", "left_eye", "right_eye" },
    { "body", "boilersuit", "coverall", "fullsuit", "full_suit", "bodycostume", "body_costume", "robe", "dress" },
    { "torso", "jacket", "coat", "cuirass", "poncho" },
    { "head", "hat", "helm", "hood", "ear", "head" },
    { "neck", "neck", "scarf", "gorget", "collar" },
    { "waist", "belt", "holster", "fanny", "waist", "belly", "tail", "pouch" },
    { "back", "back", "bag", "satchel", "cloak", "cape", "scba", "sheath", "scabbard" },
    { "shoulders", "shoulder", "pauldron" },
    { "arms", "forearm", "fore_arm", "elbow", "arm", "bracer", "vambrace" },
    { "wrists", "wrist", "watch" },
    { "hands", "hand", "glove", "gauntlet", "finger", "ring" },
    { "shins", "knee", "calf", "shin", "gaiter", "greave" },
    { "feet", "shoe", "sock", "foot", "feet", "boot", "ankle" },
    { "legs", "pant", "skirt", "short_pants", "shortpants", "shorts", "thigh", "leg", "trouser", "cuisse" },
    { "vest", "vest", "extra", "ammo", "strap", "webbing", "mail", "armor", "armour", "rig" },
    { "shirt", "shirt", "sweater", "jersey", "tank", "top", "torso", "chest" },
}

Wear.FIRST = { "torso", "shirt", "body", "legs", "feet", "head" }

local byId = {}
for _, list in ipairs({ Wear.LEFT, Wear.RIGHT, { Wear.OTHER } }) do
    for _, g in ipairs(list) do byId[g.id] = g end
end

local groupCache = {}

function Wear.groupOf(loc)
    local key = tostring(loc):gsub("^[%w_]+:", ""):lower()
    if groupCache[key] then return groupCache[key] end
    local found = Wear.OTHER
    if not key:find("ankleholster", 1, true) and not key:find("ankle_holster", 1, true) then
        for _, entry in ipairs(Wear.WORDS) do
            for i = 2, #entry do
                if found == Wear.OTHER and key:find(entry[i], 1, true) then found = byId[entry[1]] end
            end
        end
    else
        found = byId.feet
    end
    groupCache[key] = found
    return found
end

local function isLayer(item)
    local clothing = item and item:getClothingItem()
    return not clothing or not clothing:hasModel()
end

-- Painted faces and makeup are worn items too, without a model of their own
function Wear.isFacePaint(loc, item)
    return Wear.groupOf(loc).id == "face" and isLayer(item)
end

local HEADWEAR = { "hat", "hood", "helm", "mask", "head" }

function Wear.coversHead(loc, item)
    if isLayer(item) then return false end
    local group = Wear.groupOf(loc).id
    if group == "head" or group == "eyes" or group == "face" then return true end
    local key = tostring(loc):lower()
    for _, word in ipairs(HEADWEAR) do
        if key:find(word, 1, true) then return true end
    end
    return false
end

function Wear.label(g)
    return T("UI_RVFCreator_wear_" .. g.id, g.label)
end

function Wear.group(id)
    return byId[id]
end

function Wear.read(screen)
    local groups = {}
    for id in pairs(byId) do groups[id] = { slots = {}, worn = {} } end
    for _, s in ipairs(M.clothingSlots()) do
        local g = groups[Wear.groupOf(s.loc).id]
        table.insert(g.slots, s)
        if s.current then table.insert(g.worn, s) end
    end
    screen.wear = groups
    if screen.wearGroup and groups[screen.wearGroup] then return end
    for _, id in ipairs(Wear.FIRST) do
        if #groups[id].slots > 0 then screen.wearGroup = id return end
    end
    screen.wearGroup = "torso"
end

local function slotOf(screen)
    local g = screen.wear[screen.wearGroup]
    for _, s in ipairs(g.slots) do
        if s.loc == screen.wearSlot then return s end
    end
    local first = g.worn[1] or g.slots[1]
    screen.wearSlot = first and first.loc or nil
    return first
end
Wear.slotOf = slotOf

function Wear.choose(screen, group, loc)
    screen.wearGroup = group.id
    screen.wearSlot = loc
    screen:setCamera(group.camera)
    screen:clearSearch("grid")
    screen.panes.grid.scroll = 0
    screen:rebuild()
end

local function lines(label, c)
    local out = { { T("UI_RVFCreator_slot", "Slot"), label } }
    local s = c.stats or {}
    if s.warmth then table.insert(out, { T("UI_RVFCreator_warmth", "Warmth"), string.format("%d%%", math.floor(s.warmth * 100 + 0.5)) }) end
    if s.weight then table.insert(out, { T("UI_RVFCreator_weight", "Weight"), string.format("%.1f", s.weight) }) end
    return out
end

local function itemTile(pane, slot, c)
    c.stats = c.type and M.itemStats(c.type) or {}
    return { key = "item:" .. tostring(slot.loc) .. ":" .. c.index, tex = c.icon, texSize = 64, big = not c.icon and "-" or nil, picked = c.picked,
        item = c, slot = slot, card = { title = c.label, lines = lines(slot.label, c) }, fav = c.type and ("cloth:" .. c.type) or nil,
        tryOn = function()
            local before = M.clothingIndex(slot.loc)
            M.setClothing(slot.loc, c.index)
            return function() M.setClothing(slot.loc, before) end
        end,
        click = function()
            pane.screen.wearSlot = slot.loc
            pane.screen.wearGroup = Wear.groupOf(slot.loc).id
            M.setClothing(slot.loc, c.index)
            pane:changed()
        end }
end

local SORTS = { { "name", "UI_RVFCreator_sortName", "A to Z" }, { "warm", "UI_RVFCreator_sortWarm", "Warmest" }, { "light", "UI_RVFCreator_sortLight", "Lightest" } }

local function sorted(pane, choices)
    local how = pane.sort or "name"
    for _, c in ipairs(choices) do c.stats = c.type and M.itemStats(c.type) or {} end
    if how == "name" then return choices end
    table.sort(choices, function(a, b)
        if (a.type == nil) ~= (b.type == nil) then return a.type == nil end
        if how == "warm" then return (a.stats.warmth or 0) > (b.stats.warmth or 0) end
        return (a.stats.weight or 0) < (b.stats.weight or 0)
    end)
    return choices
end

local function searchTiles(pane)
    local tiles = {}
    for _, s in ipairs(M.clothingSlots()) do
        for _, c in ipairs(M.clothingChoices(s.loc)) do
            if #tiles < 120 and c.type and (S.matches(c.label, pane.search) or S.matches(s.label, pane.search)) then table.insert(tiles, itemTile(pane, s, c)) end
        end
    end
    return tiles
end

function Wear.grid(pane)
    local screen = pane.screen
    local rows = {}
    if pane.search ~= "" then
        local tiles = searchTiles(pane)
        table.insert(rows, W.header(T("UI_RVFCreator_found", "Found"), tostring(#tiles)))
        table.insert(rows, W.grid(tiles, 70, 70))
        return rows
    end
    local group = screen.wear[screen.wearGroup]
    local slot = slotOf(screen)
    if not slot then
        table.insert(rows, W.note(T("UI_RVFCreator_nothingHere", "Nothing on this mod list goes there.")))
        return rows
    end
    if #group.slots > 1 then
        local chips = {}
        for _, s in ipairs(group.slots) do
            table.insert(chips, { key = "slot:" .. tostring(s.loc), label = s.label, on = s.loc == slot.loc,
                click = function() screen.wearSlot = s.loc; pane.scroll = 0; screen:rebuild() end })
        end
        table.insert(rows, W.chips(chips))
    end
    local sorts = {}
    for _, o in ipairs(SORTS) do
        table.insert(sorts, { key = "sort:" .. o[1], label = T(o[2], o[3]), on = (pane.sort or "name") == o[1],
            click = function() pane.sort = o[1]; pane.scroll = 0; screen:rebuild() end })
    end
    table.insert(rows, W.chips(sorts))
    if not M.allClothes() then table.insert(rows, W.note(T("UI_RVFCreator_jobClothes", "This world only offers everyday clothes and those of your job. The sandbox option All Clothes Unlocked shows everything."))) end
    local tiles = {}
    for _, c in ipairs(sorted(pane, M.clothingChoices(slot.loc))) do table.insert(tiles, itemTile(pane, slot, c)) end
    return S.append(rows, S.starRows(pane, tiles, "cloth", 70, 70, slot.label))
end

local statCache = {}

function Wear.stats(fullType)
    if statCache[fullType] then return statCache[fullType] end
    local st = {}
    local ok, item = pcall(instanceItem, fullType)
    if ok and item and item.getBiteDefense then
        st = { bite = item:getBiteDefense(), scratch = item:getScratchDefense(), warmth = item:getInsulation() * 100, weight = item:getActualWeight() }
    end
    statCache[fullType] = st
    return st
end

local PARTS = { [8] = "head", [9] = "neck", [6] = "torso", [7] = "shirt", [10] = "under", [4] = "shoulders", [5] = "shoulders", [2] = "arms", [3] = "arms",
    [0] = "hands", [1] = "hands", [11] = "legs", [12] = "legs", [13] = "shins", [14] = "shins", [15] = "feet", [16] = "feet" }

local function chartSlots(screen, list, out)
    local slots = {}
    for _, g in ipairs(list) do
        local group = screen.wear[g.id]
        if #group.slots > 0 then
            local worn = group.worn[1]
            local names = {}
            for _, s in ipairs(group.worn) do table.insert(names, s.current) end
            local slot = { key = "wear:" .. g.id, label = Wear.label(g), tex = worn and worn.icon, ghost = M.itemIcon(g.ghost), count = #group.worn,
                picked = screen.wearGroup == g.id, card = { title = Wear.label(g), lines = { { T("UI_RVFCreator_outfitWears", "Wears"),
                    #names > 0 and table.concat(names, ", ") or T("UI_RVFCreator_none", "nothing") } } } }
            slot.click = function() Wear.choose(screen, g, worn and worn.loc or nil) end
            table.insert(slots, slot)
            out[g.id] = slot
        end
    end
    return slots
end

function Wear.chart(pane)
    local screen = pane.screen
    local slots, covered = {}, {}
    local left, right = chartSlots(screen, Wear.LEFT, slots), chartSlots(screen, Wear.RIGHT, slots)
    for _, list in ipairs({ Wear.LEFT, Wear.RIGHT }) do
        for _, g in ipairs(list) do
            for _, part in ipairs(g.parts) do
                if #screen.wear[g.id].worn > 0 then covered[part] = true end
            end
        end
    end
    local chosen = {}
    for _, part in ipairs(byId[screen.wearGroup].parts) do chosen[part] = true end
    return { W.chart({ female = M.isFemale(), height = pane.h, slot = 66, left = left, right = right,
        shade = function(i)
            if chosen[i] then return col.accent, 0.95 end
            if covered[i] then return col.accent, 0.38 end
            return col.white, 0.05
        end,
        part = function(i) return slots[PARTS[i]] end }) }
end

local STATS = { { "bite", "UI_RVFCreator_statBite", "Bite", "%d%%", 100 }, { "scratch", "UI_RVFCreator_statScratch", "Scratch", "%d%%", 100 },
    { "warmth", "UI_RVFCreator_warmth", "Warmth", "%d%%", 100 }, { "weight", "UI_RVFCreator_weight", "Weight", "%.1f", 6, true } }

local function format(how, v)
    if how == "%.1f" then return string.format(how, v) end
    return string.format(how, math.floor(v + 0.5))
end

local function cardHead(pane)
    local screen = pane.screen
    local off = { key = "takeoff" }
    local function shown()
        local hot = screen.hover and screen.hover.item
        if hot and hot.type then return hot.label, hot.icon, hot.type, screen.hover.slot, true end
        local s = slotOf(screen)
        local item = s and M.wornAt(s.loc)
        if item then return item:getDisplayName(), s.icon, item:getFullType(), s end
        return nil, nil, nil, s
    end
    off.click = function()
        local s = slotOf(screen)
        for _, c in ipairs(M.clothingChoices(s.loc)) do
            if not c.type then M.setClothing(s.loc, c.index) end
        end
        pane:changed()
    end
    local bw, bh = sz(104), sz(36)
    return {
        h = sz(148),
        draw = function(ui, x, y, w, h, hover)
            local name, icon, fullType, slot, trying = shown()
            local pic = sz(128)
            local tx = x + pic + sz(20)
            if not name then
                D.text(ui, slot and slot.label or Wear.label(byId[screen.wearGroup]), x, y + sz(6), col.text, D.FONT_LARGE)
                D.text(ui, T("UI_RVFCreator_nothingOn", "Nothing on. Point at a piece to try it."), x, y + sz(44), col.dim)
                return
            end
            D.texture(ui, icon, x, y + (h - pic) / 2, pic, pic)
            D.text(ui, D.fit(name, D.FONT_LARGE, w - (tx - x) - bw - sz(12)), tx, y + sz(2), col.text, D.FONT_LARGE)
            D.text(ui, slot.label .. (trying and ", " .. T("UI_RVFCreator_tryingShort", "trying it on") or ""), tx, y + sz(38), trying and col.accent or col.dim)
            if not trying then D.button(ui, x + w - bw, y + sz(4), bw, bh, T("UI_RVFCreator_takeOff", "Take off"), hover == off) end
            local st = Wear.stats(fullType)
            local cw = (w - (tx - x)) / #STATS
            for i, s in ipairs(STATS) do
                local v = st[s[1]]
                if v then
                    local sx = tx + (i - 1) * cw
                    D.text(ui, T(s[2], s[3]), sx, y + sz(78), col.dim)
                    D.textRight(ui, format(s[4], v), sx + cw - sz(18), y + sz(78), col.text)
                    D.rect(ui, sx, y + sz(104), cw - sz(18), sz(6), col.white, 0.1)
                    D.rect(ui, sx, y + sz(104), (cw - sz(18)) * math.max(0, math.min(1, v / s[5])), sz(6), s[6] and col.dim or col.good)
                end
            end
        end,
        hit = function(rx, ry, w)
            if rx >= w - bw and ry < bh + sz(4) and slotOf(screen) and M.wornAt(slotOf(screen).loc) then return off end
        end,
    }
end

local function near(a, b)
    return a and b and math.abs(a.r - b.r) < 0.02 and math.abs(a.g - b.g) < 0.02 and math.abs(a.b - b.b) < 0.02
end

function Wear.card(pane)
    local rows = { cardHead(pane) }
    local slot = slotOf(pane.screen)
    if not slot or not M.wornAt(slot.loc) then return rows end
    if M.canTint(slot.loc) then
        local tint = M.wornAt(slot.loc):getVisual():getTint()
        local now = tint and { r = tint:getRedFloat(), g = tint:getGreenFloat(), b = tint:getBlueFloat() }
        local tiles = {}
        for i, c in ipairs(S.extraColours()) do
            table.insert(tiles, { key = "tint:" .. i, colour = c, picked = near(c, now), click = function() M.setTint(slot.loc, c); pane:changed() end })
        end
        table.insert(rows, W.swatches(T("UI_RVFCreator_colour", "Colour"), tiles))
    end
    local count, current = M.textureChoices(slot.loc)
    if count > 1 then
        local opts = {}
        for i = 0, count - 1 do
            table.insert(opts, { key = "pattern:" .. i, label = T("UI_RVFCreator_patternN", "Pattern %1", i + 1), on = i == current,
                click = function() M.setTexture(slot.loc, i); pane:changed() end })
        end
        table.insert(rows, W.chips(opts))
    end
    local decals = M.decals(slot.loc)
    if #decals > 1 then
        local opts = {}
        for _, d in ipairs(decals) do
            table.insert(opts, { key = "decal:" .. d.name, label = d.name, on = d.picked, click = function() M.setDecal(slot.loc, d.name); pane:changed() end })
        end
        table.insert(rows, W.chips(opts))
    end
    return rows
end

function Wear.pockets(pane)
    local St, K = C.Start, C.Kit
    if not K.option("StartingPockets", true) then
        return { W.note(T("UI_RVFCreator_pocketsOff", "Starting pocket contents are switched off in this world's sandbox options.")) }
    end
    local tiles = {}
    for _, p in ipairs(St.pocketList()) do
        local t = S.pocketTile(pane, p, p.count)
        t.label, t.picked, t.texSize = nil, false, 64
        table.insert(tiles, t)
    end
    table.insert(tiles, { key = "pocket:add", big = "+", card = { title = T("UI_RVFCreator_pocketAdd", "Add something small") },
        click = function() pane.screen:openGrid("pockets") end })
    return { W.grid(tiles, 72, 76) }
end

function Wear.pocketText()
    return T("UI_RVFCreator_pocketRoom", "%1 of %2 weight", string.format("%.2f", C.Start.pocketWeight()), string.format("%.2f", C.Kit.option("PocketWeight", 0.5)))
end

return Wear
