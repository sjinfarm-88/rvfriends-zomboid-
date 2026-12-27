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
local St = C.Start
local K = C.Kit
local col = C.color
local T = C.text
local sz = D.px
local Look = {}
C.Look = Look

Look.TABS = {
    { id = "look", key = "UI_RVFCreator_tabLook", label = "Look", camera = "full" },
    { id = "injuries", key = "UI_RVFCreator_injuries", label = "Injuries", camera = "full" },
    { id = "implants", key = "UI_RVFCreator_implants", label = "Implants", camera = "full" },
    { id = "mood", key = "UI_RVFCreator_moodTab", label = "Mood", camera = "full" },
}

local function lineage(h)
    return function()
        local tone, skin = C.Tones.id, M.skinIndex()
        M.previewing = h
        C.Tones.fit()
        C.Body.apply()
        C.Face.apply()
        return function()
            M.previewing = nil
            C.Tones.id = tone
            if M.skinIndex() ~= skin then M.setSkin(skin) end
            C.Body.apply()
            C.Face.apply()
        end
    end
end

function Look.people(pane)
    local tiles = {}
    local current = M.heritage()
    for _, h in ipairs(M.heritages()) do
        table.insert(tiles, { key = "heritage:" .. h.id, label = h.name, oneLine = true, picked = current ~= nil and current.id == h.id, card = S.heritageCard(h),
            live = { kind = "people", id = h.id, apply = lineage(h) },
            click = function()
                local ok, clashes = M.setHeritage(h)
                if not ok and clashes then pane:flash(T("UI_RVFCreator_heritageBlocked", "Your job gives a trait this heritage can't have.")) end
                pane:changed()
            end })
    end
    if #tiles == 0 then return { W.note(T("UI_RVFCreator_noBody", "RVF Body isn't on this mod list, so every character is human.")) } end
    return { W.grid(tiles, 104, 136, #tiles <= 5 and 5 or nil) }
end

local function colourName(tiles)
    for i, t in ipairs(tiles) do if t.picked then return tostring(i) .. " / " .. #tiles end end
    return T("UI_RVFCreator_ownColour", "Own colour")
end

local function styleName(list, id)
    for _, s in ipairs(list) do if s.id == id then return s.label end end
    return ""
end

local function detailCount(fields)
    local n = 0
    for _, f in ipairs(fields) do if (C.Face.get(f) or 0) ~= 0 then n = n + 1 end end
    return n > 0 and tostring(n) or T("UI_RVFCreator_none", "nothing")
end

local function painted()
    return C.Body.shownHead() == nil
end

local function drawable()
    return painted() or C.Body.paintsDetails()
end

local function eyeRow(pane)
    return W.swatches(T("UI_RVFCreator_eyesShort", "Eyes"), S.eyeTiles(pane))
end

Look.PAGES = {
    { id = "brows", key = "UI_RVFCreator_brows", label = "Eyebrows", build = S.brows, value = S.browLabel, when = function() return painted() and C.Face.usingFace() end },
    { id = "eyes", key = "UI_RVFCreator_eyes", label = "Eye colour", build = S.eyes, when = function() return C.Face.usingFace() or C.Body.paintsDetails() end,
        value = function(pane)
            if C.Body.paintsDetails() and not C.Face.headEyes() then return T("UI_RVFCreator_eyesOwn", "This face's own") end
            return colourName(S.eyeTiles(pane))
        end },
    { id = "lines", key = "UI_RVFCreator_skinDetails", label = "Lines and scars", build = S.faceDetails, when = drawable,
        value = function() return detailCount({ "age", "freckles", "moles", "scarA", "scarB" }) end },
    { id = "makeup", key = "UI_RVFCreator_makeupTab", label = "Makeup and marks", build = S.makeup, when = drawable,
        value = function() return detailCount({ "liner", "shadow", "blush", "lips", "mark" }) end },
    { id = "beard", key = "UI_characreation_beard", label = "Beard", build = S.beard, search = true, when = function() return not M.isFemale() end,
        value = function() return styleName(M.beardStyles(), M.beard()) end },
    { id = "haircolour", key = "UI_RVFCreator_hairColour", label = "Hair colour", build = S.colour, value = function() return T("UI_RVFCreator_anyColour", "Any colour") end },
    { id = "faces", key = "UI_RVFCreator_moreFaces", label = "More faces", build = S.faces, when = function() return painted() and C.Looks.available() end,
        value = function() return tostring(#C.Looks.faces()) end },
    { id = "body", key = "UI_RVFCreator_shape", label = "Body and height", build = S.shape, camera = "full",
        value = function()
            return C.Height.available() and T("UI_RVFCreator_buildAndHeight", "%1, %2%", S.buildLabel(), C.Height.current()) or S.buildLabel()
        end },
    { id = "voice", key = "UI_characreation_voice", label = "Voice", build = S.identity, camera = "full",
        value = function()
            local now = M.voice()
            for _, v in ipairs(M.voices()) do if v.index == now then return v.label end end
        end },
    { id = "details", key = "UI_RVFCreator_details", label = "Stubble and marks", build = S.details, camera = "torso",
        value = function()
            local l, marks = M.looks(), C.Looks.state()
            return (l.hairStubble or l.beardStubble or l.chestHair or marks and #marks.details > 0) and T("UI_RVFCreator_on", "On") or T("UI_RVFCreator_none", "nothing")
        end },
    { id = "hair", key = "UI_characreation_hair", label = "Hair", build = S.hair, hidden = true },
    { id = "kitface", key = "UI_characreation_face", label = "Face", hidden = true, when = painted,
        build = function(pane)
            local rows = { W.grid(S.kitFaceTiles(pane, M.isFemale()), 112, 132) }
            if C.Face.usingFace() then table.insert(rows, eyeRow(pane)) end
            return rows
        end },
}

local function pageById(id)
    for _, p in ipairs(Look.PAGES) do if p.id == id then return p end end
end

local function opener(pane, id)
    return function() pane.screen:openLook(id) end
end

local function headTiles(pane, heads, shown)
    local tiles = {}
    local function add(id, label, picked, try, click)
        table.insert(tiles, { key = "head:" .. id, label = label, oneLine = true, picked = picked, tryOn = try, live = { kind = "try", id = "head:" .. id, apply = try },
            click = function() click(); pane:changed() end })
    end
    for _, h in ipairs(heads) do
        add(h.id, h.name, shown ~= nil and shown.id == h.id, function()
            local before = C.Body.head
            C.Body.setHead(h.id)
            return function() C.Body.setHead(before) end
        end, function() C.Body.pickHead(h.id) end)
    end
    add("painted", T("UI_RVFCreator_paintedFace", "Painted face"), shown == nil,
        function() return C.Body.paintFace(true) end, function() C.Body.paintFace() end)
    return tiles
end

function Look.home(pane)
    local rows = {}
    local heads, shown = C.Body.heads(), C.Body.shownHead()
    if #heads > 0 then
        table.insert(rows, W.header(T("UI_RVFCreator_heads", "Head"), shown and shown.name or T("UI_RVFCreator_paintedFace", "Painted face")))
        table.insert(rows, W.grid(headTiles(pane, heads, shown), 112, 132))
    end
    if #heads > 0 and not shown then
        table.insert(rows, W.link(T("UI_characreation_face", "Face"), T("UI_RVFCreator_allFaces", "%1, see all", S.faceLabel()),
            { key = "page:kitface", click = opener(pane, "kitface") }))
    elseif not shown then
        table.insert(rows, W.header(T("UI_characreation_face", "Face"), S.faceLabel()))
        table.insert(rows, W.grid(S.kitFaceTiles(pane, M.isFemale()), 112, 132))
    end
    table.insert(rows, W.swatches(T("UI_SkinColor", "Skin"), S.skinTiles(pane)))
    if #heads == 0 and C.Face.usingFace() then table.insert(rows, eyeRow(pane)) end
    local near, at, count = S.hairNear(pane, 5)
    table.insert(rows, W.link(T("UI_characreation_hair", "Hair"), T("UI_RVFCreator_allStyles", "Style %1 of %2, see all", at, count),
        { key = "page:hair", click = opener(pane, "hair") }))
    table.insert(rows, W.grid(near, 112, 132))
    table.insert(rows, W.swatches(T("UI_RVFCreator_colour", "Colour"), S.hairColourTiles(pane)))
    table.insert(rows, W.space(6))
    local options = {}
    for _, p in ipairs(Look.PAGES) do
        if not p.hidden and (not p.when or p.when()) then
            table.insert(options, { key = "page:" .. p.id, label = T(p.key, p.label), value = p.value(pane), click = opener(pane, p.id) })
        end
    end
    table.insert(rows, W.options(options, 3))
    return rows
end

function Look.page(id)
    local page = pageById(id)
    return page, function(pane)
        local rows = { W.back(T(page.key, page.label), { key = "page:back", click = opener(pane, nil) }) }
        return S.append(rows, page.build(pane))
    end
end

local PART_SIDE = { left = { 8, 9, 4, 2, 0, 11, 13, 15 }, right = { 6, 7, 5, 3, 1, 10, 12, 14, 16 } }
local WOUND_ICON = { "Base.BandageDirty", "Base.Bandage" }

function Look.injuries(pane)
    if not K.option("StartingInjuries", true) then
        return { W.note(T("UI_RVFCreator_injuriesOff", "Starting injuries are switched off in this world's sandbox options.")) }
    end
    local slots, hurt = {}, {}
    if pane.injuryPart == nil then pane.injuryPart = 8 end
    local function slot(i)
        local state = St.injury(i)
        local text = S.woundSummary(state)
        hurt[i] = text ~= ""
        slots[i] = { key = "part:" .. i, part = i, label = S.partLabel(i), picked = pane.injuryPart == i, tex = hurt[i] and M.itemIcon(WOUND_ICON[state.bandage and 2 or 1]) or nil,
            card = { title = S.partLabel(i), lines = { { T("UI_RVFCreator_wounds", "Wounds"), hurt[i] and text or T("UI_RVFCreator_none", "nothing") } } },
            click = function() pane.injuryPart = i; pane:rebuild() end }
        return slots[i]
    end
    local left, right = {}, {}
    for _, i in ipairs(PART_SIDE.left) do table.insert(left, slot(i)) end
    for _, i in ipairs(PART_SIDE.right) do table.insert(right, slot(i)) end
    local rows = { W.chart({ female = M.isFemale(), height = sz(500), slot = 48, left = left, right = right,
        shade = function(i)
            if pane.injuryPart == i then return hurt[i] and col.bad or col.accent, 0.95 end
            if hurt[i] then return col.bad, 0.7 end
            return col.white, 0.05
        end,
        part = function(i) return slots[i] end }) }
    local index = pane.injuryPart
    local state = St.injury(index)
    local function chip(key, id)
        return { key = id .. key, label = S.woundLabel(key), on = state[key] == true, click = function() St.toggleInjury(index, key); pane:rebuild() end }
    end
    local wounds, care = {}, {}
    for _, key in ipairs(K.WOUNDS) do table.insert(wounds, chip(key, "wound:")) end
    if state.scratch or state.cut or state.deep or state.burn then table.insert(care, chip("bandage", "care:")) end
    if state.deep then table.insert(care, chip("stitch", "care:")) end
    if state.fracture and K.allowed(index, "splint") then table.insert(care, chip("splint", "care:")) end
    table.insert(rows, W.header(S.partLabel(index), S.woundSummary(state)))
    table.insert(rows, W.chips(wounds))
    if #care > 0 then
        table.insert(rows, W.header(T("UI_RVFCreator_care", "Already treated")))
        table.insert(rows, W.chips(care))
    end
    table.insert(rows, W.note(T("UI_RVFCreator_injuriesNote3", "You start the game hurt there. Starting wounds never carry the zombie infection.")))
    return rows
end

local ORGANS = { left = { "brain", "eyes", "ears", "heart", "lungs", "spine", "blood" }, right = { "liver", "kidneys", "stomach", "skin", "skeleton", "power" } }
local ORGAN_PARTS = { brain = { 8 }, eyes = { 8 }, ears = { 8 }, heart = { 6 }, lungs = { 6 }, spine = { 6, 7 }, blood = { 2, 3 }, liver = { 7 }, kidneys = { 7 },
    stomach = { 7 }, skin = { 4, 5 }, skeleton = { 11, 12 }, power = { 10 } }

function Look.implants(pane)
    if not St.implantsOn() then
        return { W.note(T("UI_RVFCreator_implantsOff", "Starting implants need RVF Body with its 'Implants at character creation' option on.")) }
    end
    local list = St.implants()
    if #list == 0 then
        return { W.note(T("UI_RVFCreator_elfNoImplants", "Elves can't take implants or grafts. Pick Human or Half-elf to start with some.")) }
    end
    local bySlot, placed = {}, {}
    for _, i in ipairs(list) do
        bySlot[i.slot] = bySlot[i.slot] or {}
        table.insert(bySlot[i.slot], i)
    end
    local used, cap = St.implantCost(), St.capacity()
    local slots, filled = {}, {}
    local function side(names)
        local out = {}
        for _, name in ipairs(names) do
            local options = bySlot[name]
            placed[name] = true
            if options then
                pane.implantSlot = pane.implantSlot or name
                local on
                for _, i in ipairs(options) do if i.picked then on = i end end
                local s = { key = "islot:" .. name, label = S.slotName(name), picked = pane.implantSlot == name, tex = on and M.itemIcon(on.type), ghost = M.itemIcon(options[1].type),
                    card = { title = S.slotName(name), lines = { { T("UI_RVFCreator_implants", "Implants"), on and on.label or T("UI_RVFCreator_none", "nothing") } } },
                    click = function() pane.implantSlot = name; pane:rebuild() end }
                for _, part in ipairs(ORGAN_PARTS[name] or {}) do
                    slots[part] = slots[part] or s
                    if pane.implantSlot == name then filled[part] = 2 elseif on and not filled[part] then filled[part] = 1 end
                end
                table.insert(out, s)
            end
        end
        return out
    end
    local left, right = side(ORGANS.left), side(ORGANS.right)
    local more = {}
    for name in pairs(bySlot) do if not placed[name] then table.insert(more, name) end end
    table.sort(more)
    for _, s in ipairs(side(more)) do table.insert(right, s) end
    if not bySlot[pane.implantSlot] then pane.implantSlot = list[1].slot end
    local rows = { W.bars({ { name = T("UI_RVFCreator_capacityShort", "Body capacity"), level = used, colour = used > cap and col.bad or col.accent } }, cap),
        W.note(T("UI_RVFCreator_capacity", "Used %1 of %2. Each implant costs its load in points, one per slot. Fitness and Strength raise the limit.", used, cap)),
        W.chart({ female = M.isFemale(), height = sz(470), slot = 60, left = left, right = right,
            shade = function(i)
                if filled[i] then return col.accent, filled[i] == 2 and 0.95 or 0.4 end
                return col.white, 0.05
            end,
            part = function(i) return slots[i] end }),
        W.header(T("UI_RVFCreator_fits", "Fits: %1", S.slotName(pane.implantSlot))) }
    for _, i in ipairs(bySlot[pane.implantSlot]) do table.insert(rows, S.implantRow(pane, i, cap)) end
    return rows
end

Look.BUILD = { look = Look.home, injuries = Look.injuries, implants = Look.implants, mood = S.mood }

return Look
