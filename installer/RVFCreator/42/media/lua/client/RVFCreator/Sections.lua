require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Looks"
require "RVFCreator/Presets"
require "RVFCreator/Start"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local L = C.Looks
local S = {}
C.Sections = S

local PAD = 10
local col = C.color

local function header(title)
    return { h = D.height(D.FONT_MEDIUM) + 14, draw = function(ui, x, y, w)
        D.text(ui, title, x, y + 8, col.accent, D.FONT_MEDIUM)
    end }
end

local function note(text)
    local lines
    return { measure = function(w)
        lines = D.wrap(text, D.FONT_SMALL, w - 4)
        return #lines * D.height(D.FONT_SMALL) + 6
    end, draw = function(ui, x, y)
        for i, line in ipairs(lines) do D.text(ui, line, x, y + (i - 1) * D.height(D.FONT_SMALL), col.dim) end
    end }
end

local function costText(cost)
    if cost == 0 then return C.text("UI_RVFCreator_free", "free") end
    return string.format("%+d", -cost)
end

local function costColor(cost)
    if cost > 0 then return col.bad end
    if cost < 0 then return col.good end
    return col.dim
end

local function heritageCard(h, current, onPick)
    local lines
    local lh = D.height(D.FONT_SMALL)
    local picked = current and current.id == h.id
    return {
        measure = function(w)
            lines = {}
            for _, part in ipairs({ { h.born, col.elf }, { h.drawback, col.bad } }) do
                if part[1] then
                    for _, l in ipairs(D.wrap(part[1], D.FONT_SMALL, w - 2 * PAD)) do table.insert(lines, { l, part[2] }) end
                end
            end
            if #h.paths > 0 then
                local names = {}
                for _, p in ipairs(h.paths) do table.insert(names, C.text("UI_rvfbody_branch_" .. p, p)) end
                local t = C.text("UI_RVFCreator_paths", "Paths at level 5: ") .. table.concat(names, ", ")
                for _, l in ipairs(D.wrap(t, D.FONT_SMALL, w - 2 * PAD)) do table.insert(lines, { l, col.dim }) end
            end
            local implants = h.implants and C.text("UI_RVFCreator_implantsYes", "Can take implants") or C.text("UI_RVFCreator_implantsNo", "No implants or grafts")
            table.insert(lines, { implants, col.dim })
            return D.height(D.FONT_MEDIUM) + #lines * lh + 2 * PAD + 6
        end,
        draw = function(ui, x, y, w, hh, hot)
            D.rect(ui, x, y, w, hh - 6, picked and { r = 0.07, g = 0.19, b = 0.18 } or (hot and col.rowHover or col.row))
            D.border(ui, x, y, w, hh - 6, picked and col.elf or col.line)
            D.text(ui, h.name, x + PAD, y + PAD, col.text, D.FONT_MEDIUM)
            D.textRight(ui, costText(h.cost), x + w - PAD, y + PAD, costColor(h.cost), D.FONT_MEDIUM)
            local ty = y + PAD + D.height(D.FONT_MEDIUM)
            for i, l in ipairs(lines) do D.text(ui, l[1], x + PAD, ty + (i - 1) * lh, l[2]) end
        end,
        click = function() onPick(h) end,
    }
end

function S.heritage(screen)
    local rows = {}
    local list = M.heritages()
    if #list == 0 then
        table.insert(rows, note(C.text("UI_RVFCreator_noBody", "RVF Body isn't on this mod list, so every character is human.")))
        return rows
    end
    local current = M.heritage()
    for _, h in ipairs(list) do
        table.insert(rows, heritageCard(h, current, function(pick)
            local ok, clashes = M.setHeritage(pick)
            if not ok and clashes then screen:flash(C.text("UI_RVFCreator_heritageBlocked", "Your job gives a trait this heritage can't have.")) end
            screen:changed()
        end))
    end
    return rows
end

local function listRow(label, right, rightColor, picked, onClick, tip, icon, dim)
    local rh = math.max(D.height(D.FONT_SMALL) + 12, icon and 36 or 0)
    return {
        h = rh,
        tip = tip,
        draw = function(ui, x, y, w, hh, hot)
            D.rect(ui, x, y, w, hh - 2, picked and col.select or (hot and col.rowHover or col.row))
            local tx = x + PAD
            if icon then
                ui:drawTextureScaledAspect(icon, x + 4, y + 2, hh - 6, hh - 6, 1, 1, 1, 1)
                tx = x + hh + 4
            end
            D.text(ui, label, tx, y + (hh - 2 - D.height(D.FONT_SMALL)) / 2, dim and col.faint or col.text)
            if right then D.textRight(ui, right, x + w - PAD, y + (hh - 2 - D.height(D.FONT_SMALL)) / 2, rightColor or col.dim) end
        end,
        click = onClick,
    }
end

function S.job(screen)
    local rows = {}
    local current = M.profession()
    if current then
        table.insert(rows, header(current:getUIName()))
        table.insert(rows, note(D.plain(current:getDescription())))
        local skills = M.skills()
        if #skills > 0 then
            local parts = {}
            for _, s in ipairs(skills) do table.insert(parts, s.name .. " " .. s.level) end
            table.insert(rows, note(C.text("UI_RVFCreator_skills", "Starting skills: ") .. table.concat(parts, ", ")))
        end
    end
    table.insert(rows, header(C.text("UI_RVFCreator_allJobs", "All jobs")))
    for _, def in ipairs(M.professions(screen.search)) do
        local cost = def:getCost()
        table.insert(rows, listRow(def:getUIName(), costText(-cost), costColor(-cost), def == current,
            function() M.setProfession(def); screen:changed() end, D.plain(def:getDescription()), def:getTexture()))
    end
    return rows
end

local function traitRow(screen, t)
    local def = t.def
    local cost = def:getCost()
    local tip = D.plain(def:getDescription())
    if t.blocked and not t.picked then
        local names = {}
        for _, c in ipairs(M.clashes(def)) do table.insert(names, c:getLabel()) end
        tip = tip .. "\n" .. C.text("UI_RVFCreator_clashes", "Click to swap out: ") .. table.concat(names, ", ")
    end
    return listRow(def:getLabel(), costText(cost), costColor(cost), t.picked, function()
        if t.picked then
            M.removeTrait(def)
        else
            local ok, clashes = M.addTrait(def, true)
            if not ok and clashes then screen:flash(C.text("UI_RVFCreator_lockedClash", "A trait from your job or heritage rules this one out.")) end
        end
        screen:changed()
    end, tip, def:getTexture(), t.blocked and not t.picked)
end

function S.traits(screen)
    local rows = {}
    local picked = M.selectedTraits()
    if #picked > 0 then
        table.insert(rows, header(C.text("UI_RVFCreator_yourTraits", "Your traits")))
        for _, def in ipairs(picked) do
            local locked = def:isFree() or M.isHeritage(def) ~= nil
            table.insert(rows, listRow(def:getLabel(), locked and C.text("UI_RVFCreator_given", "given") or costText(def:getCost()),
                locked and col.elf or costColor(def:getCost()), true,
                function() if not locked then M.removeTrait(def); screen:changed() end end, D.plain(def:getDescription()), def:getTexture()))
        end
    end
    table.insert(rows, header(C.text("UI_RVFCreator_goodTraits", "Good traits")))
    for _, t in ipairs(M.traits(true, screen.search)) do
        if not t.picked then table.insert(rows, traitRow(screen, t)) end
    end
    table.insert(rows, header(C.text("UI_RVFCreator_badTraits", "Bad traits")))
    for _, t in ipairs(M.traits(false, screen.search)) do
        if not t.picked then table.insert(rows, traitRow(screen, t)) end
    end
    return rows
end

local function choiceRow(options, isOn, onPick)
    return {
        h = 34,
        draw = function(ui, x, y, w, hh)
            local bw = (w - (#options - 1) * 6) / #options
            for i, o in ipairs(options) do
                local bx = x + (i - 1) * (bw + 6)
                local on = isOn(o)
                D.rect(ui, bx, y, bw, hh - 6, on and col.select or col.row)
                D.border(ui, bx, y, bw, hh - 6, on and col.accent or col.line)
                D.textCentre(ui, o.label, bx + bw / 2, y + (hh - 6 - D.height(D.FONT_SMALL)) / 2, col.text)
            end
        end,
        click = function(mx, _, w)
            local bw = (w - (#options - 1) * 6) / #options
            local i = math.floor(mx / (bw + 6)) + 1
            if options[i] then onPick(options[i]) end
        end,
    }
end

local function swatchRow(colors, isOn, onPick)
    local size = 30
    return {
        measure = function(w)
            local per = math.max(1, math.floor(w / (size + 6)))
            return math.ceil(#colors / per) * (size + 6) + 4
        end,
        draw = function(ui, x, y, w)
            local per = math.max(1, math.floor(w / (size + 6)))
            for i, c in ipairs(colors) do
                local cx = x + ((i - 1) % per) * (size + 6)
                local cy = y + math.floor((i - 1) / per) * (size + 6)
                D.rect(ui, cx, cy, size, size, c)
                if isOn(i, c) then D.border(ui, cx - 2, cy - 2, size + 4, size + 4, col.accent) end
            end
        end,
        click = function(mx, my, w)
            local per = math.max(1, math.floor(w / (size + 6)))
            local i = math.floor(my / (size + 6)) * per + math.floor(mx / (size + 6)) + 1
            if colors[i] and (mx % (size + 6)) < size then onPick(i, colors[i]) end
        end,
    }
end

local function stepper(label, value, onStep)
    return {
        h = 34,
        draw = function(ui, x, y, w, hh)
            D.text(ui, label, x, y + (hh - 6 - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - 150, y, 40, hh - 6, "-", false)
            D.textCentre(ui, tostring(value), x + w - 85, y + (hh - 6 - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - 40, y, 40, hh - 6, "+", false)
        end,
        click = function(mx, _, w)
            if mx >= w - 150 and mx < w - 110 then onStep(-10) elseif mx >= w - 40 then onStep(10) end
        end,
    }
end

local function buttonRow(label, onClick)
    return {
        h = 36,
        draw = function(ui, x, y, w, hh, hot) D.button(ui, x, y, w, hh - 6, label, hot) end,
        click = onClick,
    }
end

function S.identity(screen)
    local rows = {}
    table.insert(rows, header(C.text("UI_RVFCreator_sex", "Body")))
    table.insert(rows, choiceRow({ { label = C.text("IGUI_char_Female", "Female"), female = true }, { label = C.text("IGUI_char_Male", "Male"), female = false } },
        function(o) return M.isFemale() == o.female end,
        function(o) M.setFemale(o.female); screen:syncNames(); screen:changed() end))
    table.insert(rows, buttonRow(C.text("UI_RVFCreator_randomName", "Random name"), function()
        SurvivorFactory.randomName(MainScreen.instance.desc)
        M.setName(MainScreen.instance.desc:getForename(), MainScreen.instance.desc:getSurname())
        screen:syncNames()
        screen:changed()
    end))
    table.insert(rows, header(C.text("UI_characreation_voice", "Voice")))
    local voiceIndex, pitch = M.voice()
    for _, v in ipairs(M.voices()) do
        table.insert(rows, listRow(v.label, nil, nil, v.index == voiceIndex, function() M.setVoice(v.index); screen:changed() end))
    end
    table.insert(rows, stepper(C.text("UI_characreation_voicepitch", "Pitch"), math.floor(pitch + 0.5), function(step)
        M.setVoice(nil, math.max(-100, math.min(100, pitch + step)))
        screen:changed()
    end))
    table.insert(rows, buttonRow(C.text("UI_characreation_playdemovoice", "Test voice"), function() M.playVoice() end))
    return rows
end

local function hsv(h, s, v)
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local m = i % 6
    if m == 0 then return { r = v, g = t, b = p } elseif m == 1 then return { r = q, g = v, b = p }
    elseif m == 2 then return { r = p, g = v, b = t } elseif m == 3 then return { r = p, g = q, b = v }
    elseif m == 4 then return { r = t, g = p, b = v } end
    return { r = v, g = p, b = q }
end

local function extraHairColors()
    local out = {}
    for _, v in ipairs({ 0.95, 0.7, 0.45 }) do
        for i = 0, 11 do table.insert(out, hsv(i / 12, 0.65, v)) end
    end
    for _, g in ipairs({ 0.05, 0.25, 0.5, 0.75, 0.95 }) do table.insert(out, { r = g, g = g, b = g }) end
    return out
end

local function near(a, b)
    return a and b and math.abs(a.r - b.r) < 0.02 and math.abs(a.g - b.g) < 0.02 and math.abs(a.b - b.b) < 0.02
end

function S.look(screen)
    local rows = {}
    table.insert(rows, header(C.text("UI_SkinColor", "Skin")))
    local skinIndex = M.skinIndex()
    table.insert(rows, swatchRow(M.skinColors(), function(i) return i == skinIndex end,
        function(i) M.setSkin(i); screen:changed() end))
    table.insert(rows, header(C.text("UI_RVFCreator_hairColour", "Hair colour")))
    local current = M.hairColor()
    local naturals = M.hairColors()
    table.insert(rows, swatchRow(naturals, function(_, c) return near(c, current) end,
        function(_, c) M.setHairColor(c); screen:changed() end))
    local extras = extraHairColors()
    table.insert(rows, swatchRow(extras, function(_, c) return near(c, current) end,
        function(_, c) M.setHairColor(c); screen:changed() end))
    local looks = M.looks()
    local toggles = { { key = "hairStubble", label = C.text("UI_RVFCreator_hairStubble", "Shaved head stubble") } }
    if not M.isFemale() then
        table.insert(toggles, { key = "beardStubble", label = C.text("UI_RVFCreator_beardStubble", "Beard stubble") })
        table.insert(toggles, { key = "chestHair", label = C.text("UI_ChestHair", "Chest hair") })
    end
    for _, t in ipairs(toggles) do
        table.insert(rows, listRow(t.label, looks[t.key] and C.text("UI_RVFCreator_on", "on") or C.text("UI_RVFCreator_off", "off"),
            looks[t.key] and col.good or col.dim, looks[t.key], function() M.setLook(t.key, not looks[t.key]); screen:changed() end))
    end
    table.insert(rows, header(C.text("UI_characreation_hair", "Hair")))
    local hair = M.hair()
    for _, s in ipairs(M.hairStyles()) do
        table.insert(rows, listRow(s.label, nil, nil, s.id == hair, function() M.setHair(s.id); screen:changed() end))
    end
    local beards = M.beardStyles()
    if #beards > 0 then
        table.insert(rows, header(C.text("UI_characreation_beard", "Beard")))
        local beard = M.beard()
        for _, s in ipairs(beards) do
            table.insert(rows, listRow(s.label, nil, nil, s.id == beard, function() M.setBeard(s.id); screen:changed() end))
        end
    end
    return rows
end

local function faceRows(rows, screen, list, onPick, title)
    if #list == 0 then return end
    table.insert(rows, header(title))
    for _, o in ipairs(list) do
        local tip = o.vision and C.text("UI_RVFCreator_vision", "Changes how well you see.") or nil
        table.insert(rows, listRow(o.label, o.picked and C.text("UI_RVFCreator_on", "on") or nil, col.good, o.picked,
            function() onPick(o.name); screen:changed() end, tip, o.icon))
    end
end

function S.face(screen)
    local rows = {}
    if not L.available() then
        table.insert(rows, note(C.text("UI_RVFCreator_noFaces", "Faces and markings come from Spongie's Character Customisation, which isn't on this mod list.")))
        return rows
    end
    faceRows(rows, screen, L.faces(), L.setFace, C.text("UI_characreation_face", "Face"))
    faceRows(rows, screen, L.details(), L.toggleDetail, C.text("UI_RVFCreator_markings", "Markings and details"))
    return rows
end

local function matches(label, search)
    return search == nil or search == "" or string.find(string.lower(label), string.lower(search), 1, true) ~= nil
end

function S.clothes(screen)
    local rows = {}
    local outfits = M.outfits()
    if #outfits > 0 then
        table.insert(rows, header(C.text("UI_RVFCreator_outfits", "Outfits")))
        table.insert(rows, buttonRow(C.text("UI_RVFCreator_randomOutfit", "Random outfit"), function() M.randomOutfit(); screen:changed() end))
        for _, o in ipairs(outfits) do
            if matches(o.label, screen.search) then
                table.insert(rows, listRow(o.label, nil, nil, false, function() M.setOutfit(o.index); screen:changed() end))
            end
        end
    end
    local slot = screen.clothingSlot
    if slot then
        table.insert(rows, header(C.text("UI_ClothingType_" .. slot, slot)))
        table.insert(rows, buttonRow(C.text("UI_RVFCreator_allSlots", "Back to all slots"), function() screen.clothingSlot = nil; screen:rebuild() end))
        if M.canTint(slot) then
            table.insert(rows, swatchRow(extraHairColors(), function() return false end,
                function(_, c) M.setTint(slot, c); screen:changed() end))
        end
        local count, current = M.textureChoices(slot)
        if count > 1 then
            local options = {}
            for i = 0, count - 1 do table.insert(options, { label = tostring(i + 1), index = i }) end
            table.insert(rows, choiceRow(options, function(o) return o.index == current end,
                function(o) M.setTexture(slot, o.index); screen:changed() end))
        end
        for _, c in ipairs(M.clothingChoices(slot)) do
            if matches(c.label, screen.search) then
                table.insert(rows, listRow(c.label, nil, nil, c.picked, function() M.setClothing(slot, c.index); screen:changed() end))
            end
        end
        return rows
    end
    table.insert(rows, header(C.text("UI_RVFCreator_slots", "What you're wearing")))
    for _, s in ipairs(M.clothingSlots()) do
        if matches(s.label, screen.search) or (s.current and matches(s.current, screen.search)) then
            table.insert(rows, listRow(s.label, s.current or C.text("UI_RVFCreator_none", "nothing"), s.current and col.text or col.faint, false,
                function() screen.clothingSlot = s.loc; screen.scroll = 0; screen:rebuild() end))
        end
    end
    return rows
end

local function presetRow(screen, preset)
    local bw = 70
    return {
        h = 34,
        draw = function(ui, x, y, w, hh, hot)
            D.rect(ui, x, y, w, hh - 2, hot and col.rowHover or col.row)
            D.text(ui, preset.name, x + PAD, y + (hh - 2 - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - 2 * bw - 6, y + 2, bw, hh - 6, C.text("UI_RVFCreator_load", "Load"), false)
            local confirm = screen.pendingDelete == preset.name
            D.button(ui, x + w - bw, y + 2, bw, hh - 6, confirm and C.text("UI_RVFCreator_sure", "Sure?") or C.text("UI_RVFCreator_delete", "Delete"), confirm)
        end,
        click = function(mx, _, w)
            if mx >= w - bw then
                if screen.pendingDelete == preset.name then
                    C.Presets.delete(preset.name)
                    screen.pendingDelete = nil
                else
                    screen.pendingDelete = preset.name
                end
                screen:rebuild()
            elseif mx >= w - 2 * bw - 6 then
                local skipped = C.Presets.apply(preset)
                screen:syncNames()
                screen:changed()
                if #skipped > 0 then
                    screen:flash(C.text("UI_RVFCreator_skipped", "Some parts aren't on this mod list and were left out: ") .. table.concat(skipped, ", "))
                end
            end
        end,
    }
end

function S.presets(screen)
    local rows = {}
    local first, last = M.name()
    local name = ((first or "") .. " " .. (last or "")):gsub("^%s+", ""):gsub("%s+$", "")
    table.insert(rows, note(C.text("UI_RVFCreator_presetNote", "Saves everything on this screen under the character's name. Saving the same name again replaces it.")))
    table.insert(rows, buttonRow(C.text("UI_RVFCreator_save", "Save as") .. " " .. name, function()
        if name == "" then return end
        if C.Presets.save(name) then screen:flash(C.text("UI_RVFCreator_saved", "Saved.")) end
        screen:rebuild()
    end))
    local list = C.Presets.load()
    if #list > 0 then table.insert(rows, header(C.text("UI_RVFCreator_presets", "Saved characters"))) end
    for _, p in ipairs(list) do table.insert(rows, presetRow(screen, p)) end
    return rows
end

local St = C.Start
local K = C.Kit

local function offNote(rows, key, fallback)
    table.insert(rows, note(C.text(key, fallback)))
    return rows
end

function S.implants(screen)
    local rows = {}
    if not St.implantsOn() then return offNote(rows, "UI_RVFCreator_implantsOff", "Starting implants need RVF Body with its 'Implants at character creation' option on.") end
    local list = St.implants()
    if #list == 0 then return offNote(rows, "UI_RVFCreator_elfNoImplants", "Elves can't take implants or grafts. Pick Human or Half-elf to start with some.") end
    table.insert(rows, note(C.text("UI_RVFCreator_capacity", "Body capacity used: %1 of %2. Each implant costs its load in points, and only one fits each slot.",
        St.implantCost(), St.capacity())))
    local slot
    for _, i in ipairs(list) do
        if i.slot ~= slot then
            slot = i.slot
            table.insert(rows, header(C.text("UI_rvfbody_slot_" .. tostring(slot), tostring(slot))))
        end
        table.insert(rows, listRow(i.label, string.format("%+d", -i.load), i.picked and col.accent or col.bad, i.picked, function()
            local ok, why = St.toggleImplant(i.type)
            if not ok and why == "capacity" then screen:flash(C.text("UI_RVFCreator_overCapacity", "That's more than this body can carry. Fitness and Strength raise the limit.")) end
            screen:changed()
        end))
    end
    return rows
end

local WOUND_LABELS = {
    scratch = "Scratch", cut = "Laceration", deep = "Deep wound", burn = "Burn", fracture = "Fracture",
    bandage = "Bandaged", stitch = "Stitched", splint = "Splinted",
}

local function woundLabel(key)
    return C.text("UI_RVFCreator_wound_" .. key, WOUND_LABELS[key])
end

local function partLabel(index)
    return BodyPartType.getDisplayName(BodyPartType.FromIndex(index))
end

local function summary(state)
    local parts = {}
    for _, key in ipairs({ "scratch", "cut", "deep", "burn", "fracture", "bandage", "stitch", "splint" }) do
        if state[key] then table.insert(parts, woundLabel(key)) end
    end
    return table.concat(parts, ", ")
end

function S.injuries(screen)
    local rows = {}
    if not K.option("StartingInjuries", true) then return offNote(rows, "UI_RVFCreator_injuriesOff", "Starting injuries are switched off in this world's sandbox options.") end
    local index = screen.injuryPart
    if index then
        local state = St.injury(index)
        table.insert(rows, header(partLabel(index)))
        table.insert(rows, buttonRow(C.text("UI_RVFCreator_allParts", "Back to the whole body"), function() screen.injuryPart = nil; screen:rebuild() end))
        for _, key in ipairs({ "scratch", "cut", "deep", "burn", "fracture" }) do
            table.insert(rows, listRow(woundLabel(key), state[key] and C.text("UI_RVFCreator_on", "on") or nil, col.bad, state[key],
                function() St.toggleInjury(index, key); screen:rebuild() end))
        end
        table.insert(rows, header(C.text("UI_RVFCreator_care", "Already treated")))
        local care = { { "bandage", state.scratch or state.cut or state.deep or state.burn }, { "stitch", state.deep },
            { "splint", state.fracture and K.allowed(index, "splint") } }
        for _, c in ipairs(care) do
            local key, open = c[1], c[2]
            table.insert(rows, listRow(woundLabel(key), state[key] and C.text("UI_RVFCreator_on", "on") or nil, col.good, state[key],
                function() if open then St.toggleInjury(index, key); screen:rebuild() end end, nil, nil, not open))
        end
        return rows
    end
    table.insert(rows, note(C.text("UI_RVFCreator_injuriesNote", "Start the game already hurt. Pick a body part to add wounds and how they were treated. Starting wounds never carry the zombie infection.")))
    for i = 0, K.partCount() - 1 do
        local state = St.injury(i)
        local text = summary(state)
        table.insert(rows, listRow(partLabel(i), text ~= "" and text or nil, col.bad, text ~= "",
            function() screen.injuryPart = i; screen.scroll = 0; screen:rebuild() end))
    end
    return rows
end

local function pocketStepper(screen, entry, count)
    return {
        h = 34,
        draw = function(ui, x, y, w, hh, hot)
            D.rect(ui, x, y, w, hh - 2, count > 0 and col.select or (hot and col.rowHover or col.row))
            D.text(ui, entry.label, x + PAD, y + (hh - 2 - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - 110, y + 2, 34, hh - 6, "-", false)
            D.textCentre(ui, tostring(count), x + w - 56, y + (hh - 2 - D.height(D.FONT_SMALL)) / 2, col.text)
            D.button(ui, x + w - 36, y + 2, 34, hh - 6, "+", false)
        end,
        click = function(mx, _, w)
            if mx >= w - 110 and mx < w - 76 then St.addPocket(entry.type, -1)
            elseif mx >= w - 36 then
                if not St.addPocket(entry.type, 1) then screen:flash(C.text("UI_RVFCreator_pocketsFull", "Your pockets are full.")) end
            end
            screen:rebuild()
        end,
    }
end

function S.pockets(screen)
    local rows = {}
    if not K.option("StartingPockets", true) then return offNote(rows, "UI_RVFCreator_pocketsOff", "Starting pocket contents are switched off in this world's sandbox options.") end
    table.insert(rows, note(C.text("UI_RVFCreator_pocketsNote", "Small things you start with: %1 of %2 weight used. Each item can weigh up to %3. Search to add more.",
        string.format("%.2f", St.pocketWeight()), string.format("%.2f", K.option("PocketWeight", 1.0)), string.format("%.2f", K.option("PocketItemWeight", 0.5)))))
    local chosen = St.pocketList()
    if #chosen > 0 then
        table.insert(rows, header(C.text("UI_RVFCreator_inPockets", "In your pockets")))
        for _, p in ipairs(chosen) do table.insert(rows, pocketStepper(screen, p, p.count)) end
    end
    local found = St.searchItems(screen.search, 30)
    if #found > 0 then
        table.insert(rows, header(C.text("UI_RVFCreator_found", "Found")))
        for _, e in ipairs(found) do table.insert(rows, pocketStepper(screen, e, St.choice.pockets[e.type] or 0)) end
    end
    return rows
end

function S.mood(screen)
    local rows = {}
    if not K.option("StartingMood", true) then return offNote(rows, "UI_RVFCreator_moodOff", "Starting mood is switched off in this world's sandbox options.") end
    table.insert(rows, note(C.text("UI_RVFCreator_moodNote", "How your character feels when the game starts.")))
    local fallback = { rested = "Rested", tired = "Tired", hungry = "Hungry and thirsty", low = "Low spirits", stressed = "Stressed", roughNight = "After a rough night" }
    for _, m in ipairs(K.MOODS) do
        table.insert(rows, listRow(C.text("UI_RVFCreator_mood_" .. m.id, fallback[m.id]), nil, nil, St.choice.mood == m.id,
            function() St.choice.mood = m.id; screen:rebuild() end))
    end
    return rows
end

S.list = {
    { id = "heritage", title = "UI_RVFCreator_heritage", fallback = "Heritage", build = S.heritage },
    { id = "job", title = "UI_RVFCreator_job", fallback = "Job", build = S.job, search = true },
    { id = "traits", title = "UI_RVFCreator_traits", fallback = "Traits", build = S.traits, search = true },
    { id = "identity", title = "UI_RVFCreator_identity", fallback = "Name and voice", build = S.identity, names = true },
    { id = "look", title = "UI_RVFCreator_look", fallback = "Skin and hair", build = S.look, face = true },
    { id = "face", title = "UI_RVFCreator_face", fallback = "Face and markings", build = S.face, face = true },
    { id = "clothes", title = "UI_RVFCreator_clothes", fallback = "Clothes", build = S.clothes, search = true },
    { id = "implants", title = "UI_RVFCreator_implants", fallback = "Implants", build = S.implants },
    { id = "injuries", title = "UI_RVFCreator_injuries", fallback = "Injuries", build = S.injuries },
    { id = "pockets", title = "UI_RVFCreator_pockets", fallback = "Pockets", build = S.pockets, search = true },
    { id = "mood", title = "UI_RVFCreator_moodTab", fallback = "Mood", build = S.mood },
    { id = "presets", title = "UI_RVFCreator_presetsTab", fallback = "Saved characters", build = S.presets },
}

return S
