require "RVFCreator/Core"
require "RVFCreator/Tones"
require "RVFCreator/Height"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Widgets"
require "RVFCreator/Looks"
require "RVFCreator/Presets"
require "RVFCreator/Start"
require "RVFCreator/Body"
require "RVFCreator/Favourites"
require "RVFCreator/Face"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local sz = D.px
local W = C.Widgets
local L = C.Looks
local St = C.Start
local K = C.Kit
local Bd = C.Body
local S = {}
C.Sections = S

local col = C.color
local T = C.text

local function pointsText(cost)
    if cost == 0 then return T("UI_RVFCreator_free", "Free") end
    if cost > 0 then return T("UI_RVFCreator_costs", "-%1 points", cost) end
    return T("UI_RVFCreator_gives", "+%1 points", -cost)
end
S.pointsText = pointsText

local function costColour(cost)
    if cost > 0 then return col.bad end
    if cost < 0 then return col.good end
    return col.dim
end
S.costColour = costColour

local function badge(cost)
    if cost == 0 then return nil end
    return string.format("%+d", -cost)
end

local function names(list)
    local out = {}
    for _, def in ipairs(list) do table.insert(out, def:getLabel()) end
    return table.concat(out, ", ")
end

local function grantedNames(def)
    local out = {}
    local ok, granted = pcall(function() return def:getGrantedTraits() end)
    if not ok or not granted then return "" end
    for i = 0, granted:size() - 1 do
        local g = CharacterTraitDefinition.getCharacterTraitDefinition(granted:get(i))
        if g then table.insert(out, g:getLabel()) end
    end
    return table.concat(out, ", ")
end

local function skillLine(def)
    local parts = {}
    for _, b in ipairs(M.boosts(def)) do
        local now = M.skillLevel(b.name)
        table.insert(parts, b.name .. " " .. now .. " > " .. math.max(0, math.min(10, now + b.level)))
    end
    return table.concat(parts, ", ")
end

local function addFact(lines, label, text, colour)
    if text and text ~= "" then table.insert(lines, { label, text, colour }) end
end

local function matches(label, search)
    return search == nil or search == "" or string.find(string.lower(label or ""), string.lower(search), 1, true) ~= nil
end

local function tryVia(get, set)
    return function(value)
        return function()
            local before = get()
            set(value)
            return function() set(before) end
        end
    end
end

local function heritageCard(h)
    local lines = {}
    addFact(lines, T("UI_RVFCreator_youGet", "You get"), h.born, col.elf)
    addFact(lines, T("UI_RVFCreator_youPay", "You pay"), h.drawback, col.bad)
    if #h.paths > 0 then
        local p = {}
        for _, id in ipairs(h.paths) do table.insert(p, T("UI_rvfbody_branch_" .. id, id)) end
        addFact(lines, T("UI_RVFCreator_later", "Later"), T("UI_RVFCreator_pathsAt", "%1 at genetics level 5", table.concat(p, " or ")))
    end
    addFact(lines, T("UI_RVFCreator_bodyFact", "Body"), h.implants and T("UI_RVFCreator_implantsYes", "Can take implants")
        or T("UI_RVFCreator_implantsNo", "No implants or grafts"))
    return { title = h.name, cost = h.cost, lines = lines }
end

function S.heritage(screen)
    local rows = {}
    local list = M.heritages()
    if #list == 0 then
        table.insert(rows, W.note(T("UI_RVFCreator_noBody", "RVF Body isn't on this mod list, so every character is human.")))
        return rows
    end
    local current = M.heritage()
    screen.idleCard = current and heritageCard(current) or nil
    local lh = D.height(D.FONT_SMALL)
    for _, h in ipairs(list) do
        local target = { key = "heritage:" .. h.id, picked = current and current.id == h.id, pickedColour = { r = 0.07, g = 0.19, b = 0.18 },
            border = col.elf, card = heritageCard(h) }
        target.click = function()
            local ok, clashes = M.setHeritage(h)
            if not ok and clashes then screen:flash(T("UI_RVFCreator_heritageBlocked", "Your job gives a trait this heritage can't have.")) end
            screen:changed()
        end
        local summary
        table.insert(rows, W.card(target, function(w)
            summary = D.wrap(h.born or (h.implants and T("UI_RVFCreator_implantsYes", "Can take implants") or ""), D.FONT_SMALL, w - sz(20))
            if #summary > 2 then summary = { summary[1], D.fit(summary[2] .. " " .. summary[3], D.FONT_SMALL, w - sz(20)) } end
            return D.height(D.FONT_MEDIUM) + #summary * lh + sz(30)
        end, function(ui, x, y, w)
            D.text(ui, h.name, x + sz(10), y + sz(8), target.picked and col.elf or col.text, D.FONT_MEDIUM)
            D.textRight(ui, pointsText(h.cost), x + w - sz(10), y + sz(10), costColour(h.cost))
            for i, l in ipairs(summary) do D.text(ui, l, x + sz(10), y + sz(12) + D.height(D.FONT_MEDIUM) + (i - 1) * lh, col.dim) end
        end))
    end
    return rows
end

local function jobCard(def)
    local lines = {}
    addFact(lines, T("UI_RVFCreator_what", "What it is"), D.plain(def:getDescription()))
    addFact(lines, T("UI_RVFCreator_skillsFact", "Skills"), skillLine(def), col.good)
    addFact(lines, T("UI_RVFCreator_comesWith", "Comes with"), grantedNames(def), col.elf)
    return { title = def:getUIName(), cost = -def:getCost(), lines = lines }
end

S.ARCHETYPES = {
    { id = "woodsman", label = "Woodsman", job = "base:lumberjack", traits = { "base:outdoorsman", "base:hiker", "base:smoker", "base:heartyappetite" }, outfit = "Woodcut", mood = "rested",
        blurb = "Lives off the land. Good with an axe, at home outdoors, always hungry." },
    { id = "medic", label = "Medic", job = "base:nurse", traits = { "base:fastreader", "base:organized", "base:cowardly", "base:smoker", "base:sundaydriver" }, outfit = "Nurse", mood = "tired",
        blurb = "Keeps the group alive. Reads fast, packs well, would rather not fight." },
    { id = "mechanic", label = "Mechanic", job = "base:mechanics", traits = { "base:inventive", "base:heartyappetite", "base:clumsy" }, outfit = "Mechanic", mood = "rested",
        blurb = "Keeps the RV running. Knows engines, eats a lot, drops things." },
    { id = "veteran", label = "Veteran", job = "base:veteran", traits = { "base:insomniac", "base:smoker" }, outfit = "Veteran", mood = "stressed",
        blurb = "Seen it before. Steady with a gun, sleeps badly." },
    { id = "farmer", label = "Farmer", job = "base:farmer", traits = { "base:gardener", "base:herbalist", "base:slowreader", "base:highthirst", "base:weightgain" }, outfit = "Farmer", mood = "rested",
        blurb = "Grows the food. Knows plants and herbs, not a reader." },
    { id = "drifter", label = "Drifter", job = "base:unemployed", traits = { "base:inconspicuous", "base:lighteater", "base:graceful", "base:smoker" }, outfit = "Survivalist", mood = "roughNight",
        blurb = "Nobody notices them. Quiet, light on food, sleeps rough." },
    { id = "cop", label = "Officer", job = "base:policeofficer", traits = { "base:eagleeyed", "base:insomniac", "base:smoker" }, outfit = "Police", mood = "tired",
        blurb = "Trained shooter with sharp eyes, too wired to sleep, never without a cigarette." },
    { id = "cook", label = "Cook", job = "base:chef", traits = { "base:irongut", "base:heartyappetite" }, outfit = "Chef", mood = "hungry",
        blurb = "Turns scraps into meals. Strong stomach, big appetite." },
}

function S.archetypes(screen)
    local rows = {}
    table.insert(rows, W.note(T("UI_RVFCreator_archNote", "A ready-made start: job, traits, clothes and mood in one click. Change anything afterwards, or Undo.")))
    local tiles = {}
    for _, a in ipairs(S.ARCHETYPES) do
        local job = C.Presets.findJob(a.job)
        if job then
            local names = {}
            for _, key in ipairs(a.traits) do
                local def = C.Presets.findTrait(key)
                if def then table.insert(names, def:getLabel()) end
            end
            local label = T("UI_RVFCreator_arch_" .. a.id, a.label)
            local lines = {}
            addFact(lines, T("UI_RVFCreator_what", "What it is"), T("UI_RVFCreator_archBlurb_" .. a.id, a.blurb))
            addFact(lines, T("UI_RVFCreator_job", "Job"), job:getUIName())
            addFact(lines, T("UI_RVFCreator_traits", "Traits"), table.concat(names, ", "))
            addFact(lines, T("UI_RVFCreator_moodTab", "Mood"), S.moodLabel(a.mood))
            table.insert(tiles, { key = "arch:" .. a.id, label = label, tex = job:getTexture(), texSize = 48, card = { title = label, lines = lines },
                click = function()
                    local skipped = C.Presets.applyArchetype(a)
                    screen:changed()
                    if #skipped > 0 then
                        screen:flash(T("UI_RVFCreator_archSkipped", "Some parts didn't fit and were left out: ") .. table.concat(skipped, ", "))
                    else
                        screen:flash(T("UI_RVFCreator_archDone", "%1 picked. Change anything you like.", label), true)
                    end
                end })
        end
    end
    table.insert(rows, W.grid(tiles, 120, 100))
    return rows
end

function S.sectorOf(def)
    local jf = HydeCoJobFair and HydeCoJobFair.JOBS
    local key = tostring(def:getType()):match(":(.+)$") or tostring(def:getType())
    local job = jf and jf[key]
    if job and job.sector then return job.sector end
    return T("UI_RVFCreator_gameJobs", "Game jobs")
end

function S.job(screen)
    local rows = {}
    local current = M.profession()
    screen.idleCard = current and jobCard(current) or nil
    local tiles = {}
    local defs = M.professions(screen.search)
    local sectors, counts = {}, {}
    for _, def in ipairs(defs) do
        local sec = S.sectorOf(def)
        if not counts[sec] then table.insert(sectors, sec); counts[sec] = 0 end
        counts[sec] = counts[sec] + 1
    end
    if #sectors > 1 then
        table.sort(sectors)
        local all = T("UI_RVFCreator_allJobs", "All jobs")
        local chips = { { key = "sector:all", label = all .. " (" .. #defs .. ")", on = screen.jobSector == nil,
            click = function() screen.jobSector = nil; screen.scroll = 0; screen:rebuild() end } }
        for _, sec in ipairs(sectors) do
            table.insert(chips, { key = "sector:" .. sec, label = sec .. " (" .. counts[sec] .. ")", on = screen.jobSector == sec,
                click = function() screen.jobSector = sec; screen.scroll = 0; screen:rebuild() end })
        end
        table.insert(rows, W.chips(chips))
    end
    local sortBy = screen.jobSort or "name"
    table.insert(rows, W.chips({
        { key = "jobsort:name", label = T("UI_RVFCreator_sortName", "A to Z"), on = sortBy == "name", click = function() screen.jobSort = "name"; screen:rebuild() end },
        { key = "jobsort:points", label = T("UI_RVFCreator_sortPoints", "Most points"), on = sortBy == "points", click = function() screen.jobSort = "points"; screen:rebuild() end },
    }))
    local shown = {}
    for _, def in ipairs(defs) do
        if not screen.jobSector or S.sectorOf(def) == screen.jobSector then table.insert(shown, def) end
    end
    if sortBy == "points" then
        table.sort(shown, function(a, b)
            if a:getCost() ~= b:getCost() then return a:getCost() > b:getCost() end
            return a:getUIName() < b:getUIName()
        end)
    end
    for _, def in ipairs(shown) do
        local cost = -def:getCost()
        table.insert(tiles, { key = "job:" .. def:getUIName(), label = def:getUIName(), tex = def:getTexture(), texSize = 48,
            badge = badge(cost), badgeColour = costColour(cost), picked = def == current, card = jobCard(def),
            click = function() M.setProfession(def); screen:changed() end })
    end
    table.insert(rows, W.grid(tiles, 104, 98))
    return rows
end

local function traitCard(def)
    local lines = {}
    addFact(lines, T("UI_RVFCreator_what", "What it is"), D.plain(def:getDescription()))
    addFact(lines, T("UI_RVFCreator_skillsFact", "Skills"), skillLine(def), col.good)
    addFact(lines, T("UI_RVFCreator_comesWith", "Comes with"), grantedNames(def), col.elf)
    local clashes = M.clashes(def)
    if #clashes > 0 and not M.hasTrait(def) then
        addFact(lines, T("UI_RVFCreator_swaps", "Swaps out"), names(clashes), col.bad)
    end
    return { title = def:getLabel(), cost = def:getCost(), lines = lines }
end

local function traitTile(screen, def, picked, blocked, locked)
    local cost = def:getCost()
    return { key = "trait:" .. def:getLabel(), label = def:getLabel(), tex = def:getTexture(), texSize = 32,
        badge = locked and T("UI_RVFCreator_given", "given") or badge(cost), badgeColour = locked and col.elf or costColour(cost),
        picked = picked, dim = blocked and not picked, card = traitCard(def),
        click = function()
            if locked then return end
            if picked then
                M.removeTrait(def)
            else
                local ok, clashes = M.addTrait(def, true)
                if not ok and clashes then screen:flash(T("UI_RVFCreator_lockedClash", "A trait from your job or heritage rules this one out.")) end
            end
            screen:changed()
        end }
end

local function traitGrid(screen, positive)
    local tiles = {}
    for _, t in ipairs(M.traits(positive, screen.search)) do
        table.insert(tiles, traitTile(screen, t.def, t.picked, t.blocked))
    end
    return W.grid(tiles, 96, 84), #tiles
end

function S.skillRows()
    local list = {}
    for _, sk in ipairs(M.skills()) do
        if (sk.level or 0) ~= 0 then table.insert(list, { name = sk.name, level = sk.level, colour = sk.level > 0 and col.good or col.bad }) end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    local rows = { W.header(T("UI_RVFCreator_yourSkills", "Your starting skills"), T("UI_RVFCreator_skillsLive", "from job, traits and heritage")) }
    if #list == 0 then
        table.insert(rows, W.note(T("UI_RVFCreator_noSkills", "No skill bonuses yet.")))
    else
        table.insert(rows, W.bars(list, 10))
    end
    return rows
end

local function traitsBuild(kind)
    return function(screen)
        local rows = S.skillRows()
        if kind == "yours" then
            local tiles = {}
            for _, def in ipairs(M.selectedTraits()) do
                local locked = def:isFree() or M.isHeritage(def) ~= nil or M.isGranted(def)
                table.insert(tiles, traitTile(screen, def, true, false, locked))
            end
            if #tiles == 0 then
                table.insert(rows, W.note(T("UI_RVFCreator_noTraits", "You haven't picked any traits yet.")))
            else
                table.insert(rows, W.note(T("UI_RVFCreator_yoursNote", "Click a trait to drop it. Traits from your job or heritage are given and stay.")))
                table.insert(rows, W.grid(tiles, 96, 84))
            end
            return rows
        end
        if kind ~= "bad" then
            local grid, n = traitGrid(screen, true)
            table.insert(rows, W.header(T("UI_RVFCreator_goodTraits", "Good traits"), tostring(n)))
            table.insert(rows, grid)
        end
        if kind ~= "good" then
            local grid, n = traitGrid(screen, false)
            table.insert(rows, W.header(T("UI_RVFCreator_badTraits", "Bad traits"), tostring(n)))
            table.insert(rows, grid)
        end
        return rows
    end
end

local function buildCard(b)
    local lines = {}
    if not b.ready then
        addFact(lines, T("UI_RVFCreator_status", "Status"), T("UI_RVFCreator_notMade", "Not made yet. It unlocks when the body model has it."), col.dim)
    elseif b.id == Bd.GAME then
        addFact(lines, T("UI_RVFCreator_bodyFact", "Body"), T("UI_RVFCreator_gameBody", "The game's own body, the same one everyone else has."))
    else
        addFact(lines, T("UI_RVFCreator_bodyFact", "Body"), T("UI_RVFCreator_ourBody", "Our own RVF body. Everyone in the world sees it on you."))
    end
    return { title = T("UI_RVFCreator_build_" .. b.build, b.build), lines = lines }
end

function S.shape(screen)
    local rows = {}
    table.insert(rows, W.header(T("UI_RVFCreator_sex", "Body")))
    local female = M.isFemale()
    table.insert(rows, W.chips({
        { key = "sex:f", label = T("IGUI_char_Female", "Female"), on = female, click = function() M.setFemale(true); Bd.apply(); screen:syncNames(); screen:changed() end },
        { key = "sex:m", label = T("IGUI_char_Male", "Male"), on = not female, click = function() M.setFemale(false); Bd.apply(); screen:syncNames(); screen:changed() end },
    }))
    local builds = Bd.builds()
    if #builds > 1 then
        table.insert(rows, W.header(T("UI_RVFCreator_buildTitle", "Build")))
        local tiles = {}
        for _, b in ipairs(builds) do
            local tile = { key = "build:" .. b.build, label = T("UI_RVFCreator_build_" .. b.build, b.build), big = string.upper(string.sub(b.build, 1, 1)),
                picked = Bd.current() == b.build, dim = not b.ready, card = buildCard(b) }
            if b.ready then
                tile.tryOn = function()
                    local before, auto = Bd.choice, Bd.auto
                    Bd.set(b.build)
                    return function()
                        Bd.choice, Bd.auto = before, auto
                        Bd.apply()
                    end
                end
                tile.click = function() Bd.set(b.build); screen:changed() end
            end
            table.insert(tiles, tile)
        end
        table.insert(rows, W.grid(tiles, 84, 76))
    end
    if C.Height.available() then
        local Ht = C.Height
        local lo, hi, def = Ht.range()
        local now = Ht.current()
        local tryHeight = function(v)
            return function()
                Ht.preview(screen.avatar, v)
                return function() Ht.preview(screen.avatar) end
            end
        end
        table.insert(rows, W.header(T("UI_RVFCreator_height", "Height"), T("UI_RVFCreator_heightTip", "The range depends on your heritage. The long mark is its usual height.")))
        table.insert(rows, W.slider(lo, hi, now, def, function(v) return v .. "%" end, function(v) Ht.set(v); screen:changed() end, tryHeight))
    end
    table.insert(rows, W.header(T("UI_SkinColor", "Skin")))
    local tones = C.Tones.list()
    if tones then
        local current = C.Tones.current()
        local tiles = {}
        local tryTone = tryVia(function() return C.Tones.current() end, C.Tones.set)
        for _, tone in ipairs(tones) do
            table.insert(tiles, { key = "tone:" .. tone.id, colour = C.Tones.colour(tone), picked = current and current.id == tone.id,
                tryOn = tryTone(tone), label = C.Tones.label(tone), click = function() C.Tones.set(tone); screen:changed() end })
        end
        table.insert(rows, W.grid(tiles, 84, 76))
        return rows
    end
    local skin = M.skinIndex()
    local tiles = {}
    local trySkin = tryVia(M.skinIndex, M.setSkin)
    for i, c in ipairs(M.skinColors()) do
        table.insert(tiles, { key = "skin:" .. i, colour = c, picked = i == skin, tryOn = trySkin(i),
            label = T("UI_RVFCreator_tone", "Tone %1", i), oneLine = true,
            click = function() M.setSkin(i); screen:changed() end })
    end
    table.insert(rows, W.grid(tiles, 64, 64))
    return rows
end

function S.identity(screen)
    local rows = {}
    table.insert(rows, W.space(44))
    table.insert(rows, W.button(T("UI_RVFCreator_randomName", "Random name"), function()
        SurvivorFactory.randomName(MainScreen.instance.desc)
        M.setName(MainScreen.instance.desc:getForename(), MainScreen.instance.desc:getSurname())
        screen:syncNames()
        screen:changed()
    end))
    table.insert(rows, W.header(T("UI_characreation_voice", "Voice")))
    local voiceIndex, pitch = M.voice()
    local opts = {}
    for _, v in ipairs(M.voices()) do
        table.insert(opts, { key = "voice:" .. v.index, label = v.label, on = v.index == voiceIndex,
            click = function() M.setVoice(v.index); M.playVoice(); screen:changed() end })
    end
    table.insert(rows, W.chips(opts))
    table.insert(rows, W.stepper(T("UI_characreation_voicepitch", "Pitch"), math.floor(pitch + 0.5), function(step)
        M.setVoice(nil, math.max(-100, math.min(100, pitch + step)))
        screen:changed()
    end, 10))
    table.insert(rows, W.button(T("UI_characreation_playdemovoice", "Test voice"), function() M.playVoice() end))
    return rows
end

local function skinColour()
    return M.skinColors()[M.skinIndex()] or { r = 0.8, g = 0.65, b = 0.5 }
end

function S.faces(screen)
    local rows = {}
    if not L.available() then
        table.insert(rows, W.note(T("UI_RVFCreator_noFaces", "Faces and markings come from Spongie's Character Customisation, which isn't on this mod list.")))
        return rows
    end
    local game, photo = {}, {}
    for _, o in ipairs(L.faces()) do table.insert(o.photo and photo or game, o) end
    local showPhoto = screen.facePhoto == true and #photo > 0
    local opts = { { key = "faces:game", label = T("UI_RVFCreator_gameStyle", "Game style (%1)", #game), on = not showPhoto,
        click = function() screen.facePhoto = false; screen.scroll = 0; screen:rebuild() end } }
    if #photo > 0 then
        table.insert(opts, { key = "faces:photo", label = T("UI_RVFCreator_photoStyle", "Photo style (%1)", #photo), on = showPhoto,
            click = function() screen.facePhoto = true; screen.scroll = 0; screen:rebuild() end })
    end
    table.insert(rows, W.chips(opts))
    if showPhoto then
        table.insert(rows, W.note(T("UI_RVFCreator_photoWarn", "Photo style faces are drawn at four times the game's detail and stand out next to clothes and other players."), col.bad))
    end
    local backing = skinColour()
    local tiles = {}
    local tryFace = tryVia(L.face, function(name) if name then L.setFace(name) end end)
    for _, o in ipairs(showPhoto and photo or game) do
        local tex = L.texture(o)
        local lines = {}
        if o.vision then addFact(lines, T("UI_RVFCreator_note", "Note"), T("UI_RVFCreator_vision", "Changes how well you see."), col.bad) end
        if o.photo then addFact(lines, T("UI_RVFCreator_style", "Style"), T("UI_RVFCreator_photoShort", "Photo style"), col.bad) end
        table.insert(tiles, { key = "face:" .. o.name, label = o.label, face = tex, backing = tex and backing or nil, tex = not tex and o.icon or nil, texSize = 32,
            picked = o.picked, flag = o.photo, card = { title = o.label, lines = lines }, tryOn = tryFace(o.name), fav = "face:" .. o.name,
            click = function() L.setFace(o.name); screen:changed() end })
    end
    return S.append(rows, S.starRows(screen, tiles, "face", 92, 112))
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

local BROW_COLOURS = {
    { r = 0.06, g = 0.05, b = 0.05 }, { r = 0.17, g = 0.11, b = 0.07 }, { r = 0.33, g = 0.21, b = 0.12 },
    { r = 0.45, g = 0.20, b = 0.10 }, { r = 0.68, g = 0.52, b = 0.30 }, { r = 0.50, g = 0.49, b = 0.47 }, { r = 0.86, g = 0.85, b = 0.82 },
}

local function kitFaceTiles(screen, female)
    local Fc = C.Face
    local FK = C.FaceKit
    local backing = skinColour()
    local try = tryVia(function() return Fc.get("face") end, function(v) Fc.set("face", v, true) end)
    local tiles = { { key = "kitface:0", label = T("UI_RVFCreator_kitOff", "Off"), big = "-", dim = not Fc.usingFace(), picked = not Fc.usingFace(),
        click = function() Fc.off(); screen:changed() end } }
    for i, name in ipairs(female and FK.FACES.F or FK.FACES.M) do
        local tex = Fc.faceTexture(i)
        table.insert(tiles, { key = "kitface:" .. i, label = T("UI_RVFCreator_kitFace_" .. name, name), face = tex, backing = tex and backing or nil,
            picked = Fc.get("face") == i, tryOn = try(i), fav = "kitface:" .. i,
            click = function() Fc.set("face", i); screen:changed() end })
    end
    return tiles
end

local function kitBrowTiles(screen)
    local Fc = C.Face
    local FK = C.FaceKit
    local base = Fc.faceTexture(Fc.get("face"))
    local tint = Fc.get("browColour")
    local try = tryVia(function() return Fc.get("brows") end, function(v) Fc.set("brows", v, true) end)
    local tiles = { { key = "kitbrow:0", label = T("UI_RVFCreator_none", "nothing"), face = base, picked = Fc.get("brows") == 0, tryOn = try(0),
        click = function() Fc.set("brows", 0); screen:changed() end } }
    for i, name in ipairs(FK.BROWS) do
        table.insert(tiles, { key = "kitbrow:" .. i, label = T("UI_RVFCreator_kitBrow_" .. name, name), face = base,
            layers = { { tex = Fc.browTexture(i), tint = tint } }, picked = Fc.get("brows") == i, tryOn = try(i),
            click = function() Fc.set("brows", i); screen:changed() end })
    end
    return tiles
end

local function colourTiles(screen, colours, current, set, prefix, try)
    local tiles = {}
    for i, c in ipairs(colours) do
        table.insert(tiles, { key = prefix .. i, colour = c, picked = current ~= nil and math.abs(c.r - current.r) < 0.02 and math.abs(c.g - current.g) < 0.02
            and math.abs(c.b - current.b) < 0.02, tryOn = try and try(c) or nil, click = function() set(c); screen:changed() end })
    end
    return W.grid(tiles, 34, 34)
end

function S.faceKit(screen)
    local Fc = C.Face
    local FK = C.FaceKit
    local rows = { W.note(T("UI_RVFCreator_kitNote", "Our own faces, drawn to match the game's look and your skin tone. Picking one takes off the face from the other tab.")) }
    table.insert(rows, W.header(T("UI_characreation_face", "Face")))
    table.insert(rows, W.grid(kitFaceTiles(screen, M.isFemale()), 92, 112))
    if not Fc.usingFace() then return rows end

    local side = screen.eyeSide or "both"
    local function eyeNow()
        return side == "R" and Fc.get("eyeR") or Fc.get("eyeL")
    end
    local function setEye(c) Fc.setEyes(c, side ~= "both" and side or nil) end
    local function tryEye(c)
        return function()
            local l, r = Fc.get("eyeL"), Fc.get("eyeR")
            setEye(c)
            return function() Fc.setEyes(l, "L"); Fc.setEyes(r, "R") end
        end
    end
    table.insert(rows, W.header(T("UI_RVFCreator_eyes", "Eye colour")))
    local chips = {}
    for _, o in ipairs({ { "both", "UI_RVFCreator_eyesBoth", "Both eyes" }, { "L", "UI_RVFCreator_eyeLeft", "Left eye" }, { "R", "UI_RVFCreator_eyeRight", "Right eye" } }) do
        table.insert(chips, { key = "eyeside:" .. o[1], label = T(o[2], o[3]), on = side == o[1],
            click = function() screen.eyeSide = o[1]; screen:rebuild() end })
    end
    table.insert(rows, W.chips(chips))
    local eyeList = {}
    for _, e in ipairs(FK.EYE_COLOURS) do table.insert(eyeList, { r = e.r, g = e.g, b = e.b }) end
    table.insert(rows, colourTiles(screen, eyeList, eyeNow(), setEye, "eye:", tryEye))
    table.insert(rows, W.picker(screen.eyeHue or 0.58, eyeNow(), hsv, function(h) screen.eyeHue = h; screen:rebuild() end,
        function(c) setEye(c); screen:changed() end, tryEye))

    table.insert(rows, W.header(T("UI_RVFCreator_brows", "Eyebrows")))
    table.insert(rows, W.grid(kitBrowTiles(screen), 92, 112))
    if Fc.get("brows") > 0 then
        local browNow = Fc.get("browColour")
        local tryBrow = tryVia(function() return Fc.get("browColour") end, function(c) Fc.set("browColour", c, true) end)
        local setBrow = function(c) Fc.set("browColour", c) end
        local list = {}
        local hair = M.hairColor()
        if hair then table.insert(list, { r = hair.r * 0.85, g = hair.g * 0.85, b = hair.b * 0.85 }) end
        for _, c in ipairs(BROW_COLOURS) do table.insert(list, c) end
        table.insert(rows, W.header(T("UI_RVFCreator_browColour", "Eyebrow colour"), T("UI_RVFCreator_firstMatches", "First one matches your hair")))
        table.insert(rows, colourTiles(screen, list, browNow, setBrow, "browc:", tryBrow))
    end
    return rows
end

local SCAR_COLOURS = {
    { r = 0.92, g = 0.55, b = 0.55 }, { r = 0.85, g = 0.62, b = 0.58 }, { r = 0.93, g = 0.84, b = 0.78 },
    { r = 0.55, g = 0.38, b = 0.32 }, { r = 0.36, g = 0.24, b = 0.2 },
}
local FRECKLE_COLOURS = {
    { r = 0.78, g = 0.55, b = 0.35 }, { r = 0.62, g = 0.38, b = 0.22 }, { r = 0.48, g = 0.28, b = 0.16 }, { r = 0.32, g = 0.2, b = 0.12 },
}
local MAKEUP_COLOURS = {
    liner = { { r = 0.06, g = 0.05, b = 0.05 }, { r = 0.3, g = 0.2, b = 0.13 }, { r = 0.15, g = 0.2, b = 0.45 }, { r = 0.2, g = 0.4, b = 0.25 }, { r = 0.45, g = 0.2, b = 0.5 } },
    shadow = { { r = 0.45, g = 0.3, b = 0.35 }, { r = 0.55, g = 0.42, b = 0.3 }, { r = 0.3, g = 0.3, b = 0.32 }, { r = 0.45, g = 0.3, b = 0.55 }, { r = 0.3, g = 0.45, b = 0.55 }, { r = 0.6, g = 0.5, b = 0.3 } },
    blush = { { r = 0.85, g = 0.45, b = 0.45 }, { r = 0.88, g = 0.55, b = 0.45 }, { r = 0.7, g = 0.35, b = 0.4 }, { r = 0.6, g = 0.32, b = 0.28 } },
    lips = { { r = 0.6, g = 0.15, b = 0.18 }, { r = 0.75, g = 0.35, b = 0.38 }, { r = 0.5, g = 0.28, b = 0.25 }, { r = 0.35, g = 0.1, b = 0.15 }, { r = 0.85, g = 0.45, b = 0.45 }, { r = 0.15, g = 0.1, b = 0.12 } },
}
local MARK_COLOURS = {
    { r = 0.85, g = 0.78, b = 0.5 }, { r = 0.85, g = 0.86, b = 0.9 }, { r = 0.25, g = 0.38, b = 0.18 }, { r = 0.2, g = 0.3, b = 0.55 },
    { r = 0.1, g = 0.1, b = 0.12 }, { r = 0.55, g = 0.15, b = 0.15 }, { r = 0.95, g = 0.95, b = 0.95 },
}
local AGELESS = { highelf = true, woodelf = true, darkelf = true }
S.AGELESS = AGELESS

function S.ageMax()
    local h = M.heritage()
    if h and AGELESS[h.id] then return 1 end
    return #C.FaceKit.AGES
end

local function detailTexture(name, n)
    return getTexture(string.format("media/textures/RVFFaces/Detail/%s%d.png", name, n))
end

local function previewBase()
    local Fc = C.Face
    return Fc.faceTexture(Fc.usingFace() and Fc.get("face") or 1)
end

function S.creatorFaceEditor(screen)
    local Fc = C.Face
    return {
        get = function(field) return Fc.get(field) end,
        set = function(field, value) Fc.setDetail(field, value); screen:changed() end,
        try = function(field) return tryVia(function() return Fc.get(field) end, function(v) Fc.setDetail(field, v, true) end) end,
        base = previewBase,
        tone = function() return C.FaceKit.toneOf(MainScreen.instance.desc:getHumanVisual()) + 1 end,
        ageMax = S.ageMax,
    }
end

local function detailTiles(ed, field, names, texName, tint, textureOf, max)
    local base = ed.base()
    local try = ed.try and ed.try(field)
    local tiles = { { key = field .. ":0", label = T("UI_RVFCreator_none", "nothing"), face = base, picked = (ed.get(field) or 0) == 0, tryOn = try and try(0),
        click = function() ed.set(field, 0) end } }
    for i, name in ipairs(names) do
        if not max or i <= max then
            table.insert(tiles, { key = field .. ":" .. i, label = T("UI_RVFCreator_detail_" .. name, name), face = base,
                layers = { { tex = detailTexture(texName, textureOf and textureOf(i) or i), tint = tint } }, picked = ed.get(field) == i, tryOn = try and try(i),
                click = function() ed.set(field, i) end })
        end
    end
    return W.grid(tiles, 92, 112)
end

local function detailColours(ed, field, list)
    local d
    for _, x in ipairs(C.FaceKit.DETAILS) do if x.colour == field then d = x end end
    local now = ed.get(field) or (d and d.default)
    local try = ed.try and ed.try(field)
    local tiles = {}
    for i, c in ipairs(list) do
        table.insert(tiles, { key = field .. ":" .. i, colour = c, picked = now ~= nil and math.abs(c.r - now.r) < 0.02 and math.abs(c.g - now.g) < 0.02
            and math.abs(c.b - now.b) < 0.02, tryOn = try and try(c), click = function() ed.set(field, c) end })
    end
    return W.grid(tiles, 34, 34)
end

function S.faceDetails(screen, ed)
    ed = ed or S.creatorFaceEditor(screen)
    local FK = C.FaceKit
    local rows = { W.note(T("UI_RVFCreator_detailsNote", "Lines, freckles, moles and scars over any face, ours or from More faces.")) }
    local ageTint = FK.AGE_TINTS[ed.tone()]
    local ageMax = ed.ageMax()
    table.insert(rows, W.header(T("UI_RVFCreator_age", "Age"), ageMax < #FK.AGES and T("UI_RVFCreator_agelessElves", "Elves don't show their years") or nil))
    table.insert(rows, detailTiles(ed, "age", FK.AGES, "Age", ageTint, nil, ageMax))

    table.insert(rows, W.header(T("UI_RVFCreator_freckles", "Freckles")))
    local spread = ed.get("freckleSpread") or 0
    local chips = {}
    for i, o in ipairs({ { "UI_RVFCreator_frecklesCentre", "Nose and cheeks" }, { "UI_RVFCreator_frecklesAll", "Whole face" } }) do
        table.insert(chips, { key = "frspread:" .. i, label = T(o[1], o[2]), on = spread == i - 1,
            click = function() ed.set("freckleSpread", i - 1) end })
    end
    table.insert(rows, W.chips(chips))
    local frTint = ed.get("freckleColour") or FRECKLE_COLOURS[2]
    table.insert(rows, detailTiles(ed, "freckles", FK.FRECKLES, "Freckles", frTint, function(i) return (i - 1) * 2 + spread + 1 end))
    if (ed.get("freckles") or 0) > 0 then table.insert(rows, detailColours(ed, "freckleColour", FRECKLE_COLOURS)) end

    table.insert(rows, W.header(T("UI_RVFCreator_moles", "Moles")))
    table.insert(rows, detailTiles(ed, "moles", FK.MOLES, "Moles", FK.MOLE_TINT))

    local scTint = ed.get("scarColour") or SCAR_COLOURS[2]
    table.insert(rows, W.header(T("UI_RVFCreator_scar1", "Scar")))
    table.insert(rows, detailTiles(ed, "scarA", FK.SCARS, "Scar", scTint))
    if (ed.get("scarA") or 0) > 0 then
        table.insert(rows, W.header(T("UI_RVFCreator_scar2", "Second scar")))
        table.insert(rows, detailTiles(ed, "scarB", FK.SCARS, "Scar", scTint))
        table.insert(rows, W.header(T("UI_RVFCreator_scarColour", "Scar colour"), T("UI_RVFCreator_scarColourTip", "Fresh, healing, healed, then darker for darker skin")))
        table.insert(rows, detailColours(ed, "scarColour", SCAR_COLOURS))
    end
    return rows
end

function S.makeup(screen, ed)
    ed = ed or S.creatorFaceEditor(screen)
    local FK = C.FaceKit
    local rows = { W.note(T("UI_RVFCreator_makeupNote", "Any colour, three strengths. The game's own makeup at a mirror still works on top.")) }
    for _, o in ipairs({ { "liner", "Liner", "UI_RVFCreator_liner", "Eyeliner" }, { "shadow", "Shadow", "UI_RVFCreator_shadow", "Eye shadow" },
        { "blush", "Blush", "UI_RVFCreator_blush", "Blush" }, { "lips", "Lips", "UI_RVFCreator_lips", "Lips" } }) do
        local field, tex = o[1], o[2]
        local colourField = field .. "Colour"
        local list = MAKEUP_COLOURS[field]
        table.insert(rows, W.header(T(o[3], o[4])))
        table.insert(rows, detailTiles(ed, field, FK.STRENGTHS, tex, ed.get(colourField) or list[1]))
        if (ed.get(field) or 0) > 0 then table.insert(rows, detailColours(ed, colourField, list)) end
    end
    table.insert(rows, W.header(T("UI_RVFCreator_marks", "Face marks"), T("UI_RVFCreator_marksTip", "Designs from each lineage, worn by anyone")))
    table.insert(rows, detailTiles(ed, "mark", FK.MARKS, "Mark", ed.get("markColour") or MARK_COLOURS[1]))
    if (ed.get("mark") or 0) > 0 then table.insert(rows, detailColours(ed, "markColour", MARK_COLOURS)) end
    return rows
end

function S.starRows(screen, tiles, prefix, size, height, title)
    local F = C.Favourites
    local byFav, starred = {}, {}
    for _, t in ipairs(tiles) do
        if t.fav then
            byFav[t.fav] = t
            local click = t.click
            if click and not t.favWrapped then
                t.favWrapped = true
                t.click = function() F.used(t.fav); click() end
            end
            t.rightClick = function() F.toggle(t.fav); screen:rebuild() end
            if F.starred(t.fav) then
                t.badge = "*"
                t.badgeColour = col.accent
                table.insert(starred, t)
            end
        end
    end
    local recent = {}
    for _, key in ipairs(F.recent(prefix)) do
        if byFav[key] then table.insert(recent, byFav[key]) end
        if #recent >= 6 then break end
    end
    local rows = {}
    if #starred > 0 then
        table.insert(rows, W.header(T("UI_RVFCreator_starred", "Starred"), tostring(#starred)))
        table.insert(rows, W.grid(starred, size, height))
    end
    if #recent > 0 then
        table.insert(rows, W.header(T("UI_RVFCreator_recent", "Recently picked")))
        table.insert(rows, W.grid(recent, size, height))
    end
    table.insert(rows, W.header(title or T("UI_RVFCreator_everything", "Everything"), tostring(#tiles)))
    table.insert(rows, W.grid(tiles, size, height))
    return rows
end

local function append(rows, more)
    for _, r in ipairs(more) do table.insert(rows, r) end
    return rows
end
S.append = append

local function styleTiles(screen, list, current, set, prefix, kind)
    local tiles = {}
    local try = tryVia(current, set)
    for _, s in ipairs(list) do
        if matches(s.label, screen.search) then
            table.insert(tiles, { key = prefix .. s.id, label = s.label, oneLine = true, picked = s.id == current(), tryOn = try(s.id),
                fav = kind .. ":" .. s.id, live = { kind = kind, id = s.id }, click = function() set(s.id); screen:changed() end })
        end
    end
    return S.starRows(screen, tiles, kind, 104, 126)
end

function S.hair(screen)
    return append({ W.note(T("UI_RVFCreator_starNote", "Point at anything to try it on, click to keep it, right-click to star it.")) },
        styleTiles(screen, M.hairStyles(), M.hair, M.setHair, "hair:", "hair"))
end

function S.beard(screen)
    return append({ W.note(T("UI_RVFCreator_starNote", "Point at anything to try it on, click to keep it, right-click to star it.")) },
        styleTiles(screen, M.beardStyles(), M.beard, M.setBeard, "beard:", "beard"))
end

local function extraColours()
    local out = {}
    for _, v in ipairs({ 0.95, 0.7, 0.45 }) do
        for i = 0, 11 do table.insert(out, hsv(i / 12, 0.65, v)) end
    end
    for _, g in ipairs({ 0.05, 0.25, 0.5, 0.75, 0.95 }) do table.insert(out, { r = g, g = g, b = g }) end
    return out
end
S.extraColours = extraColours

local function near(a, b)
    return a and b and math.abs(a.r - b.r) < 0.02 and math.abs(a.g - b.g) < 0.02 and math.abs(a.b - b.b) < 0.02
end

local function swatches(screen, colours, current, set, prefix, try)
    local tiles = {}
    for i, c in ipairs(colours) do
        table.insert(tiles, { key = prefix .. i, colour = c, picked = near(c, current) or false, tryOn = try and try(c) or nil,
            click = function() set(c); screen:changed() end })
    end
    return W.grid(tiles, 34, 34)
end

function S.colour(screen)
    local rows = {}
    local current = M.hairColor()
    local try = tryVia(M.hairColor, function(c) if c then M.setHairColor(c) end end)
    table.insert(rows, W.header(T("UI_RVFCreator_natural", "Natural")))
    table.insert(rows, swatches(screen, M.hairColors(), current, M.setHairColor, "hc:", try))
    table.insert(rows, W.header(T("UI_RVFCreator_dyed", "Dyed")))
    table.insert(rows, swatches(screen, extraColours(), current, M.setHairColor, "hx:", try))
    table.insert(rows, W.header(T("UI_RVFCreator_anyColour", "Any colour")))
    table.insert(rows, W.picker(screen.pickHue or 0.08, current, hsv, function(h) screen.pickHue = h; screen:rebuild() end,
        function(c) M.setHairColor(c); screen:changed() end, try))
    return rows
end

function S.details(screen)
    local rows = {}
    local looks = M.looks()
    local opts = { { key = "look:hairStubble", label = T("UI_RVFCreator_hairStubble", "Shaved head stubble"), on = looks.hairStubble,
        click = function() M.setLook("hairStubble", not looks.hairStubble); screen:changed() end } }
    if not M.isFemale() then
        table.insert(opts, { key = "look:beardStubble", label = T("UI_RVFCreator_beardStubble", "Beard stubble"), on = looks.beardStubble,
            click = function() M.setLook("beardStubble", not looks.beardStubble); screen:changed() end })
        table.insert(opts, { key = "look:chestHair", label = T("UI_ChestHair", "Chest hair"), on = looks.chestHair,
            click = function() M.setLook("chestHair", not looks.chestHair); screen:changed() end })
    end
    table.insert(rows, W.chips(opts))
    if L.available() then
        local tiles = {}
        for _, o in ipairs(L.details()) do
            local lines = {}
            if o.vision then addFact(lines, T("UI_RVFCreator_note", "Note"), T("UI_RVFCreator_vision", "Changes how well you see."), col.bad) end
            table.insert(tiles, { key = "detail:" .. o.name, label = o.label, tex = o.icon, texSize = 32, picked = o.picked,
                card = { title = o.label, lines = lines },
                tryOn = not o.picked and function() L.toggleDetail(o.name); return function() L.toggleDetail(o.name) end end or nil,
                click = function() L.toggleDetail(o.name); screen:changed() end })
        end
        if #tiles > 0 then
            table.insert(rows, W.header(T("UI_RVFCreator_markings", "Markings and details")))
            table.insert(rows, W.grid(tiles, 92, 84))
        end
    end
    return rows
end

S.REGIONS = {
    { id = "under", label = "Underwear", at = { 0.035, 0.48 }, camera = "legs",
        words = { "underwear", "bra", "boxer", "brief", "codpiece", "belly", "groin", "tights", "stocking", "garter", "panties" } },
    { id = "head", label = "Head", at = { 0, 0.93 }, camera = "face",
        words = { "hat", "helmet", "mask", "eye", "ear", "nose", "face", "makeup", "balaclava", "glasses", "head", "lip" } },
    { id = "neck", label = "Neck", at = { 0.035, 0.80 }, camera = "face", words = { "neck", "scarf", "gorget", "necklace", "collar" } },
    { id = "torso", label = "Body", at = { 0, 0.67 }, camera = "torso",
        words = { "robe", "poncho", "cloak", "coverall", "boilersuit", "suit", "coat", "jacket", "cuirass", "vest", "apron", "sweater", "jersey",
            "dress", "smock", "tunic", "shirt", "top", "tank", "torso", "chest", "body" } },
    { id = "waist", label = "Waist and gear", at = { -0.06, 0.53 }, camera = "torso",
        words = { "belt", "fanny", "holster", "sheath", "ammo", "strap", "sling", "waist", "pouch", "back", "bag", "pack", "tail", "webbing", "scabbard" } },
    { id = "arms", label = "Arms", at = { 0.118, 0.62 }, camera = "torso", words = { "arm", "elbow", "shoulder", "wrist", "sleeve", "bracer", "watch" } },
    { id = "hands", label = "Hands", at = { -0.145, 0.45 }, camera = "torso", words = { "hand", "glove", "finger", "ring" } },
    { id = "legs", label = "Legs", at = { 0.055, 0.30 }, camera = "legs", words = { "pant", "leg", "skirt", "thigh", "knee", "calf", "gaiter", "short", "trouser", "jean" } },
    { id = "feet", label = "Feet", at = { -0.055, 0.04 }, camera = "feet", words = { "shoe", "sock", "foot", "feet", "ankle", "boot", "toe" } },
}
S.REGION_OTHER = { id = "other", label = "Other" }

function S.regionOf(loc)
    local key = tostring(loc):gsub("^[%w_]+:", ""):lower()
    for _, r in ipairs(S.REGIONS) do
        for rank, w in ipairs(r.words) do
            if key:find(w, 1, true) then return r, rank end
        end
    end
    return S.REGION_OTHER, 99
end

local function regionLabel(r)
    return T("UI_RVFCreator_region_" .. r.id, r.label)
end

local function regionSlots(region)
    local out = {}
    for _, s in ipairs(M.clothingSlots()) do
        if S.regionOf(s.loc) == region then table.insert(out, s) end
    end
    table.sort(out, function(a, b)
        if (a.current ~= nil) ~= (b.current ~= nil) then return a.current ~= nil end
        local _, ra = S.regionOf(a.loc)
        local _, rb = S.regionOf(b.loc)
        if ra ~= rb then return ra < rb end
        return a.label < b.label
    end)
    return out
end

local function openRegion(screen, region)
    screen.clothingRegion = region.id
    screen.clothingSlot = nil
    screen.scroll = 0
    screen:setCamera(region.camera or "full")
    screen:rebuild()
end

local function regionById(id)
    for _, r in ipairs(S.REGIONS) do if r.id == id then return r end end
    if id == "other" then return S.REGION_OTHER end
    return nil
end

function S.clothingSpots(screen)
    local spots = {}
    local worn = {}
    for _, s in ipairs(M.clothingSlots()) do
        if s.current then worn[S.regionOf(s.loc)] = true end
    end
    for _, r in ipairs(S.REGIONS) do
        table.insert(spots, { key = "region:" .. r.id, at = r.at, label = regionLabel(r), on = screen.clothingRegion == r.id,
            colour = worn[r] and col.good or nil, click = function() openRegion(screen, r) end })
    end
    return spots
end

local function regionChips(screen)
    local counts, worn = {}, {}
    for _, s in ipairs(M.clothingSlots()) do
        local r = S.regionOf(s.loc)
        counts[r] = (counts[r] or 0) + 1
        if s.current then worn[r] = (worn[r] or 0) + 1 end
    end
    local chips = {}
    local list = {}
    for _, id in ipairs({ "head", "neck", "torso", "arms", "hands", "waist", "under", "legs", "feet", "other" }) do table.insert(list, regionById(id)) end
    for _, r in ipairs(list) do
        if counts[r] then
            local label = regionLabel(r) .. ((worn[r] or 0) > 0 and (" (" .. worn[r] .. ")") or "")
            table.insert(chips, { key = "region:" .. r.id, label = label, on = screen.clothingRegion == r.id, click = function() openRegion(screen, r) end })
        end
    end
    return W.chips(chips)
end

local function wornList(screen)
    local rows = {}
    local tiles = {}
    for _, s in ipairs(M.clothingSlots()) do
        if s.current then
            local region = S.regionOf(s.loc)
            table.insert(tiles, { key = "worn:" .. s.loc, label = s.current, tex = s.icon, texSize = 40, big = not s.icon and "+" or nil,
                card = { title = s.current, lines = { { T("UI_RVFCreator_slot", "Slot"), s.label } } },
                click = function()
                    screen.clothingRegion = region.id
                    screen.clothingSlot = s.loc
                    screen.scroll = 0
                    screen:setCamera(region.camera or "full")
                    screen:rebuild()
                end })
        end
    end
    table.insert(rows, W.header(T("UI_RVFCreator_wearingNow", "Wearing now"), tostring(#tiles)))
    if #tiles > 0 then table.insert(rows, W.grid(tiles, 92, 96)) end
    return rows
end

local function searchAll(screen)
    local rows = {}
    local tiles = {}
    for _, s in ipairs(M.clothingSlots()) do
        for _, c in ipairs(M.clothingChoices(s.loc)) do
            if c.type and (matches(c.label, screen.search) or matches(s.label, screen.search)) and #tiles < 120 then
                local loc = s.loc
                table.insert(tiles, { key = "find:" .. loc .. ":" .. c.index, label = c.label, tex = c.icon, texSize = 40, big = not c.icon and "-" or nil,
                    picked = c.picked, card = { title = c.label, lines = { { T("UI_RVFCreator_slot", "Slot"), s.label } } },
                    click = function() M.setClothing(loc, c.index); screen:changed() end })
            end
        end
    end
    table.insert(rows, W.header(T("UI_RVFCreator_found", "Found"), tostring(#tiles)))
    table.insert(rows, W.grid(tiles, 92, 96))
    return rows
end

function S.wearing(screen)
    local rows = {}
    table.insert(rows, W.note(T("UI_RVFCreator_regionNote", "Click a part of your body, or pick one below, to see what you can wear there. Point at an item to try it on.")))
    table.insert(rows, regionChips(screen))
    if screen.search and screen.search ~= "" then return append(rows, searchAll(screen)) end
    local region = regionById(screen.clothingRegion)
    if not region then return append(rows, wornList(screen)) end
    local slots = regionSlots(region)
    if #slots == 0 then return append(rows, wornList(screen)) end
    local slot = screen.clothingSlot
    local inRegion = false
    for _, s in ipairs(slots) do if s.loc == slot then inRegion = true end end
    if not inRegion then slot = slots[1].loc; screen.clothingSlot = slot end
    local tiles = {}
    for _, s in ipairs(slots) do
        local loc = s.loc
        table.insert(tiles, { key = "slot:" .. loc, label = s.label .. "\n" .. (s.current or T("UI_RVFCreator_none", "nothing")), tex = s.icon, texSize = 32,
            big = not s.icon and "+" or nil, dim = s.current == nil, picked = loc == slot,
            click = function() screen.clothingSlot = loc; screen.scroll = 0; screen:rebuild() end })
    end
    table.insert(rows, W.header(regionLabel(region), tostring(#slots)))
    table.insert(rows, W.grid(tiles, 104, 84))
    local label = M.slotLabel(slot)
    table.insert(rows, W.header(label))
    if M.canTint(slot) then
        table.insert(rows, W.header(T("UI_RVFCreator_colour", "Colour")))
        table.insert(rows, swatches(screen, extraColours(), nil, function(c) M.setTint(slot, c) end, "tint:"))
    end
    local count, current = M.textureChoices(slot)
    if count > 1 then
        table.insert(rows, W.header(T("UI_RVFCreator_pattern", "Pattern")))
        local opts = {}
        for i = 0, count - 1 do
            table.insert(opts, { key = "pattern:" .. i, label = tostring(i + 1), on = i == current,
                click = function() M.setTexture(slot, i); screen:changed() end })
        end
        table.insert(rows, W.chips(opts))
    end
    local decals = M.decals(slot)
    if #decals > 1 then
        table.insert(rows, W.header(T("UI_RVFCreator_decal", "Print")))
        local opts = {}
        for _, d in ipairs(decals) do
            table.insert(opts, { key = "decal:" .. d.name, label = d.name, on = d.picked, click = function() M.setDecal(slot, d.name); screen:changed() end })
        end
        table.insert(rows, W.chips(opts))
    end
    local sort = screen.clothSort or "name"
    local sorts = {}
    for _, o in ipairs({ { "name", T("UI_RVFCreator_sortName", "A to Z") }, { "warm", T("UI_RVFCreator_sortWarm", "Warmest") },
        { "light", T("UI_RVFCreator_sortLight", "Lightest") } }) do
        table.insert(sorts, { key = "sort:" .. o[1], label = o[2], on = sort == o[1], click = function() screen.clothSort = o[1]; screen:rebuild() end })
    end
    table.insert(rows, W.chips(sorts))
    local choices = {}
    for _, c in ipairs(M.clothingChoices(slot)) do
        if matches(c.label, screen.search) then
            c.stats = c.type and M.itemStats(c.type) or {}
            table.insert(choices, c)
        end
    end
    if sort ~= "name" then
        table.sort(choices, function(a, b)
            if (a.type == nil) ~= (b.type == nil) then return a.type == nil end
            if sort == "warm" then return (a.stats.warmth or 0) > (b.stats.warmth or 0) end
            return (a.stats.weight or 0) < (b.stats.weight or 0)
        end)
    end
    local tiles = {}
    local try = tryVia(function() return M.clothingIndex(slot) end, function(i) M.setClothing(slot, i) end)
    for _, c in ipairs(choices) do
        do
            local lines = { { T("UI_RVFCreator_slot", "Slot"), label } }
            if c.stats.warmth then table.insert(lines, { T("UI_RVFCreator_warmth", "Warmth"), string.format("%d%%", math.floor(c.stats.warmth * 100 + 0.5)) }) end
            if c.stats.weight then table.insert(lines, { T("UI_RVFCreator_weight", "Weight"), string.format("%.1f", c.stats.weight) }) end
            table.insert(tiles, { key = "item:" .. slot .. ":" .. c.index, label = c.label, tex = c.icon, texSize = 40, big = not c.icon and "-" or nil,
                picked = c.picked, tryOn = try(c.index), card = { title = c.label, lines = lines },
                fav = c.type and ("cloth:" .. c.type) or nil,
                click = function() M.setClothing(slot, c.index); screen:changed() end })
        end
    end
    return append(rows, S.starRows(screen, tiles, "cloth", 92, 96, T("UI_RVFCreator_items", "Items")))
end

function S.outfits(screen)
    local rows = {}
    table.insert(rows, W.note(T("UI_RVFCreator_outfitsNote", "A whole outfit to start from. Change single pieces afterwards under Wearing.")))
    table.insert(rows, W.button(T("UI_RVFCreator_randomOutfit", "Random outfit"), function() M.randomOutfit(); screen:changed() end))
    local tiles = {}
    for _, o in ipairs(M.namedOutfits()) do
        local contents = M.outfitContents(o.id)
        local names, icon = {}, nil
        for _, it in ipairs(contents) do
            table.insert(names, it.label)
            icon = icon or M.itemIcon(it.type)
        end
        local lines = { { T("UI_RVFCreator_outfitWears", "Wears"), #names > 0 and table.concat(names, ", ") or T("UI_RVFCreator_none", "nothing") } }
        table.insert(tiles, { key = "outfit:" .. o.id, label = o.label, tex = icon, texSize = 40, badge = #names > 0 and tostring(#names) or nil,
            card = { title = o.label, lines = lines }, click = function() M.setOutfit(o.index); screen:changed() end })
    end
    table.insert(rows, W.grid(tiles, 112, 100))
    return rows
end

local WOUNDS = { scratch = "Scratch", cut = "Laceration", deep = "Deep wound", burn = "Burn", fracture = "Fracture",
    bandage = "Bandaged", stitch = "Stitched", splint = "Splinted" }

local function woundLabel(key)
    return T("UI_RVFCreator_wound_" .. key, WOUNDS[key])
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

S.MODEL_AT = {
    Head = { 0, 0.885 }, Neck = { 0, 0.79 }, Torso_Upper = { 0, 0.70 }, Torso_Lower = { 0, 0.585 },
    Groin = { 0, 0.49 }, UpperArm_L = { 0.112, 0.68 }, ForeArm_L = { 0.13, 0.56 }, Hand_L = { 0.145, 0.45 },
    UpperLeg_L = { 0.055, 0.39 }, LowerLeg_L = { 0.05, 0.17 }, Foot_L = { 0.055, 0.035 }, UpperArm_R = { -0.112, 0.68 },
    ForeArm_R = { -0.13, 0.56 }, Hand_R = { -0.145, 0.45 }, UpperLeg_R = { -0.055, 0.39 }, LowerLeg_R = { -0.05, 0.17 },
    Foot_R = { -0.055, 0.035 },
}

function S.injurySpots(screen)
    if not K.option("StartingInjuries", true) then return nil end
    local spots = {}
    for i = 0, K.partCount() - 1 do
        local at = S.MODEL_AT[K.partName(i)]
        if at then
            local hurt = summary(St.injury(i)) ~= ""
            table.insert(spots, { key = "part:" .. i, at = at, label = partLabel(i), on = screen.injuryPart == i, colour = hurt and col.bad or nil,
                click = function() screen.injuryPart = i; screen:rebuild() end })
        end
    end
    return spots
end

function S.injuries(screen)
    local rows = {}
    if not K.option("StartingInjuries", true) then
        table.insert(rows, W.note(T("UI_RVFCreator_injuriesOff", "Starting injuries are switched off in this world's sandbox options.")))
        return rows
    end
    table.insert(rows, W.note(T("UI_RVFCreator_injuriesNote2", "Click a spot on your body, or a part below, to start the game already hurt there. Starting wounds never carry the zombie infection.")))
    local chips = {}
    for i = 0, K.partCount() - 1 do
        if S.MODEL_AT[K.partName(i)] then
            local hurt = summary(St.injury(i)) ~= ""
            table.insert(chips, { key = "part:" .. i, label = partLabel(i) .. (hurt and " *" or ""), on = screen.injuryPart == i,
                click = function() screen.injuryPart = i; screen:rebuild() end })
        end
    end
    table.insert(rows, W.chips(chips))
    local index = screen.injuryPart
    if index then
        local state = St.injury(index)
        table.insert(rows, W.header(partLabel(index)))
        local opts = {}
        for _, key in ipairs(K.WOUNDS) do
            table.insert(opts, { key = "wound:" .. key, label = woundLabel(key), on = state[key] == true,
                click = function() St.toggleInjury(index, key); screen:rebuild() end })
        end
        table.insert(rows, W.chips(opts))
        local care = {}
        local open = { bandage = state.scratch or state.cut or state.deep or state.burn, stitch = state.deep,
            splint = state.fracture and K.allowed(index, "splint") }
        for _, key in ipairs({ "bandage", "stitch", "splint" }) do
            if open[key] then
                table.insert(care, { key = "care:" .. key, label = woundLabel(key), on = state[key] == true,
                    click = function() St.toggleInjury(index, key); screen:rebuild() end })
            end
        end
        if #care > 0 then
            table.insert(rows, W.header(T("UI_RVFCreator_care", "Already treated")))
            table.insert(rows, W.chips(care))
        end
    end
    return rows
end

function S.infoRow(target, title, text, right, rightColour, icon)
    local lh = D.height(D.FONT_SMALL)
    local lines
    local iconW = icon and sz(44) or 0
    return W.card(target, function(w)
        lines = D.wrap(text or "", D.FONT_SMALL, w - sz(24) - iconW)
        if #lines > 3 then lines = { lines[1], lines[2], D.fit(lines[3] .. " " .. lines[4], D.FONT_SMALL, w - sz(24) - iconW) } end
        return math.max(D.height(D.FONT_MEDIUM) + #lines * lh + sz(30), icon and sz(60) or 0)
    end, function(ui, x, y, w)
        if icon then D.texture(ui, icon, x + sz(8), y + sz(8), sz(36), sz(36)) end
        local tx = x + sz(10) + iconW
        D.text(ui, title, tx, y + sz(8), target.picked and col.accent or col.text, D.FONT_MEDIUM)
        if right then D.textRight(ui, right, x + w - sz(10), y + sz(10), rightColour or col.dim) end
        for i, l in ipairs(lines) do D.text(ui, l, tx, y + sz(12) + D.height(D.FONT_MEDIUM) + (i - 1) * lh, col.dim) end
    end)
end

S.SLOT_AT = {
    brain = { 0, 0.94 }, eyes = { 0.03, 0.905 }, ears = { 0.065, 0.89 }, heart = { 0.025, 0.70 }, lungs = { -0.04, 0.715 },
    liver = { -0.035, 0.625 }, stomach = { 0.035, 0.62 }, kidneys = { -0.03, 0.57 }, spine = { 0, 0.66 }, skin = { 0.11, 0.60 },
    skeleton = { -0.1, 0.40 }, blood = { -0.13, 0.56 }, power = { 0.03, 0.535 },
}

local function slotName(slot)
    return T("UI_rvfbody_slot_" .. tostring(slot), tostring(slot))
end

local function implantEffect(i)
    local short = tostring(i.type):gsub("^RVFBody%.", "")
    local fx = getTextOrNull("UI_rvfbody_fx_" .. short)
    local kind = i.kind == "cyber" and T("UI_RVFCreator_kindCyber", "Machine: runs on power, charge it with a battery.")
        or T("UI_RVFCreator_kindGraft", "Living graft: needs no power.")
    return (fx and (fx .. ". ") or "") .. kind
end

function S.implantSpots(screen)
    if not St.implantsOn() then return nil end
    local counts, picked = {}, {}
    for _, i in ipairs(St.implants()) do
        counts[i.slot] = (counts[i.slot] or 0) + 1
        if i.picked then picked[i.slot] = true end
    end
    local spots = {}
    for slot in pairs(counts) do
        local at = S.SLOT_AT[slot]
        if at then
            table.insert(spots, { key = "islot:" .. slot, at = at, label = slotName(slot), on = screen.implantSlot == slot,
                colour = picked[slot] and col.elf or nil,
                click = function() screen.implantSlot = screen.implantSlot ~= slot and slot or nil; screen.scroll = 0; screen:rebuild() end })
        end
    end
    return spots
end

function S.implants(screen)
    local rows = {}
    if not St.implantsOn() then
        table.insert(rows, W.note(T("UI_RVFCreator_implantsOff", "Starting implants need RVF Body with its 'Implants at character creation' option on.")))
        return rows
    end
    local list = St.implants()
    if #list == 0 then
        table.insert(rows, W.note(T("UI_RVFCreator_elfNoImplants", "Elves can't take implants or grafts. Pick Human or Half-elf to start with some.")))
        return rows
    end
    local used, cap = St.implantCost(), St.capacity()
    table.insert(rows, W.bars({ { name = T("UI_RVFCreator_capacityShort", "Body capacity"), level = used, colour = used > cap and col.bad or col.elf } }, cap))
    table.insert(rows, W.note(T("UI_RVFCreator_capacity", "Used %1 of %2. Each implant costs its load in points, one per slot. Fitness and Strength raise the limit.", used, cap)))
    table.insert(rows, W.note(T("UI_RVFCreator_implantSpots", "Click a spot on your body, or a part below, to see what fits there.")))
    local slots, seen, picked = {}, {}, {}
    for _, i in ipairs(list) do
        if not seen[i.slot] then seen[i.slot] = true; table.insert(slots, i.slot) end
        if i.picked then picked[i.slot] = true end
    end
    local chips = { { key = "islot:all", label = T("UI_RVFCreator_allParts", "Everywhere"), on = screen.implantSlot == nil,
        click = function() screen.implantSlot = nil; screen.scroll = 0; screen:rebuild() end } }
    for _, slot in ipairs(slots) do
        table.insert(chips, { key = "islot:" .. slot, label = slotName(slot) .. (picked[slot] and " *" or ""), on = screen.implantSlot == slot,
            click = function() screen.implantSlot = slot; screen.scroll = 0; screen:rebuild() end })
    end
    table.insert(rows, W.chips(chips))
    local slot
    for _, i in ipairs(list) do
        if (screen.implantSlot == nil or screen.implantSlot == i.slot) and matches(i.label .. " " .. implantEffect(i), screen.search) then
            if i.slot ~= slot then
                slot = i.slot
                table.insert(rows, W.header(slotName(slot)))
            end
            local target = { key = "implant:" .. i.type, picked = i.picked,
                card = { title = i.label, cost = i.load, lines = { { T("UI_RVFCreator_slot", "Slot"), slotName(i.slot) },
                    { T("UI_RVFCreator_does", "Does"), implantEffect(i) },
                    { T("UI_RVFCreator_load", "Load"), T("UI_RVFCreator_loadOf", "%1 of your %2 capacity", i.load, cap) } } } }
            target.click = function()
                local ok, why = St.toggleImplant(i.type)
                if not ok and why == "capacity" then screen:flash(T("UI_RVFCreator_overCapacity", "That's more than this body can carry. Fitness and Strength raise the limit.")) end
                screen:changed()
            end
            table.insert(rows, S.infoRow(target, i.label, implantEffect(i), pointsText(i.load), costColour(i.load), M.itemIcon(i.type)))
        end
    end
    return rows
end

local function pocketTile(screen, entry, count)
    return { key = "pocket:" .. entry.type, label = entry.label, tex = M.itemIcon(entry.type), texSize = 36, picked = count > 0,
        badge = count > 0 and ("x" .. count) or nil, badgeColour = col.accent,
        card = { title = entry.label, lines = { { T("UI_RVFCreator_how", "How"), T("UI_RVFCreator_pocketHow", "Click to add one. Right-click to take one out.") } } },
        click = function()
            if not St.addPocket(entry.type, 1) then screen:flash(T("UI_RVFCreator_pocketsFull", "Your pockets are full.")) end
            screen:rebuild()
        end,
        rightClick = function() St.addPocket(entry.type, -1); screen:rebuild() end }
end

function S.pockets(screen)
    local rows = {}
    if not K.option("StartingPockets", true) then
        table.insert(rows, W.note(T("UI_RVFCreator_pocketsOff", "Starting pocket contents are switched off in this world's sandbox options.")))
        return rows
    end
    local limit = K.option("PocketWeight", 0.5)
    table.insert(rows, W.bars({ { name = T("UI_RVFCreator_weight", "Weight"), level = St.pocketWeight(), colour = col.accent } }, limit))
    table.insert(rows, W.note(T("UI_RVFCreator_pocketsNote", "Small things you start with: %1 of %2 weight used. Each item can weigh up to %3. Search to add more.",
        string.format("%.2f", St.pocketWeight()), string.format("%.2f", limit), string.format("%.2f", K.option("PocketItemWeight", 0.3)))))
    local chosen = St.pocketList()
    if #chosen > 0 then
        local tiles = {}
        for _, p in ipairs(chosen) do table.insert(tiles, pocketTile(screen, p, p.count)) end
        table.insert(rows, W.header(T("UI_RVFCreator_inPockets", "In your pockets")))
        table.insert(rows, W.grid(tiles, 92, 88))
    end
    local found = St.searchItems(screen.search, 40)
    if #found > 0 then
        local tiles = {}
        for _, e in ipairs(found) do table.insert(tiles, pocketTile(screen, e, St.choice.pockets[e.type] or 0)) end
        table.insert(rows, W.header(T("UI_RVFCreator_found", "Found")))
        table.insert(rows, W.grid(tiles, 92, 88))
    end
    return rows
end

local MOODS = { rested = "Rested", tired = "Tired", hungry = "Hungry and thirsty", low = "Low spirits", stressed = "Stressed", roughNight = "After a rough night" }

function S.moodLabel(id)
    return T("UI_RVFCreator_mood_" .. id, MOODS[id] or id)
end

function S.mood(screen)
    local rows = {}
    if not K.option("StartingMood", true) then
        table.insert(rows, W.note(T("UI_RVFCreator_moodOff", "Starting mood is switched off in this world's sandbox options.")))
        return rows
    end
    table.insert(rows, W.note(T("UI_RVFCreator_moodNote", "How your character feels when the game starts.")))
    local tiles = {}
    for _, m in ipairs(K.MOODS) do
        table.insert(tiles, { key = "mood:" .. m.id, label = S.moodLabel(m.id), picked = St.choice.mood == m.id,
            click = function() St.choice.mood = m.id; screen:rebuild() end })
    end
    table.insert(rows, W.grid(tiles, 130, 48))
    local m = K.mood(St.choice.mood) or K.MOODS[1]
    table.insert(rows, W.header(T("UI_RVFCreator_moodEffect", "How it starts you off")))
    table.insert(rows, W.bars(S.moodBars(m), 10))
    return rows
end

S.MOOD_STATS = { { "FATIGUE", "Tiredness", 0 }, { "ENDURANCE", "Endurance", 1 }, { "HUNGER", "Hunger", 0 }, { "THIRST", "Thirst", 0 },
    { "UNHAPPINESS", "Unhappiness", 0 }, { "BOREDOM", "Boredom", 0 }, { "STRESS", "Stress", 0 } }

function S.moodBars(m)
    local out = {}
    for _, st in ipairs(S.MOOD_STATS) do
        local v = m.set[st[1]]
        if v == nil then v = st[3] end
        local good = st[1] == "ENDURANCE"
        local level = math.floor(v * 10 + 0.5)
        table.insert(out, { name = T("UI_RVFCreator_stat_" .. st[1], st[2]), level = level,
            colour = (good and level >= 7 or not good and level <= 2) and col.good or col.bad })
    end
    return out
end

local function traitList()
    local out = {}
    for _, def in ipairs(M.selectedTraits()) do
        if not M.isHeritage(def) then table.insert(out, def:getLabel()) end
    end
    return table.concat(out, ", ")
end

local function kitSummary()
    local parts = {}
    for index, state in pairs(St.choice.injuries) do table.insert(parts, partLabel(index) .. ": " .. summary(state)) end
    table.sort(parts)
    local implants = {}
    for _, i in ipairs(St.pickedImplants()) do table.insert(implants, i.label) end
    local pockets = {}
    for _, p in ipairs(St.pocketList()) do table.insert(pockets, p.label .. (p.count > 1 and (" x" .. p.count) or "")) end
    return table.concat(parts, "; "), table.concat(implants, ", "), table.concat(pockets, ", ")
end

function S.buildLabel()
    local build = Bd.current()
    if not build or build == Bd.GAME then return T("UI_RVFCreator_build_game", "Game body") end
    return T("UI_RVFCreator_build_" .. build, build)
end

function S.review(screen)
    local rows = {}
    local h = M.heritage()
    local prof = M.profession()
    local wounds, implants, pockets = kitSummary()
    local first, last = M.name()
    local facts = {}
    addFact(facts, T("UI_RVFCreator_nameFact", "Name"), (first or "") .. " " .. (last or ""))
    addFact(facts, T("UI_RVFCreator_heritage", "Heritage"), h and h.name or "", col.elf)
    addFact(facts, T("UI_RVFCreator_job", "Job"), prof and prof:getUIName() or "")
    addFact(facts, T("UI_RVFCreator_traits", "Traits"), traitList())
    addFact(facts, T("UI_RVFCreator_bodyFact", "Body"), (M.isFemale() and T("IGUI_char_Female", "Female") or T("IGUI_char_Male", "Male")) .. ", " .. S.buildLabel())
    addFact(facts, T("UI_RVFCreator_wounds", "Wounds"), wounds, col.bad)
    addFact(facts, T("UI_RVFCreator_implants", "Implants"), implants, col.elf)
    addFact(facts, T("UI_RVFCreator_pockets", "Pockets"), pockets)
    addFact(facts, T("UI_RVFCreator_moodTab", "Mood"), S.moodLabel(St.choice.mood))
    table.insert(rows, W.facts(facts))
    local skills = M.skills()
    if #skills > 0 then
        table.insert(rows, W.header(T("UI_RVFCreator_skillsFact", "Skills")))
        table.insert(rows, W.bars(skills, 10))
    end
    if M.canPlay() then
        table.insert(rows, W.button(T("UI_RVFCreator_play", "Play"), function() screen:play() end, true))
    else
        table.insert(rows, W.note(T("UI_RVFCreator_overBudgetTip", "You've spent more points than you have. Drop a good trait or take a bad one."), col.bad))
    end
    return rows
end

local function presetRow(screen, preset)
    local load = { key = "load:" .. preset.name, click = function() S.loadPreset(screen, preset) end }
    local code = { key = "code:" .. preset.name, click = function() S.copyCode(screen, preset) end }
    local del = { key = "delete:" .. preset.name, click = function()
        if screen.pendingDelete == preset.name then
            C.Presets.delete(preset.name)
            screen.pendingDelete = nil
        else
            screen.pendingDelete = preset.name
        end
        screen:rebuild()
    end }
    local bw = sz(66)
    local sub = (preset.heritage or "") .. "  -  " .. (preset.job or "")
    return {
        h = sz(58),
        draw = function(ui, x, y, w, hh, hover)
            D.rect(ui, x, y, w, hh - sz(6), col.row)
            D.border(ui, x, y, w, hh - sz(6), col.line)
            D.text(ui, D.fit(preset.name, D.FONT_MEDIUM, w - 3 * bw - sz(46)), x + sz(10), y + sz(6), col.text, D.FONT_MEDIUM)
            D.text(ui, D.fit(sub, D.FONT_SMALL, w - 3 * bw - sz(46)), x + sz(10), y + sz(8) + D.height(D.FONT_MEDIUM), col.dim)
            D.button(ui, x + w - 3 * bw - sz(20), y + sz(10), bw, hh - sz(26), T("UI_RVFCreator_load", "Load"), hover == load, true)
            D.button(ui, x + w - 2 * bw - sz(14), y + sz(10), bw, hh - sz(26), T("UI_RVFCreator_code", "Code"), hover == code)
            local confirm = screen.pendingDelete == preset.name
            D.button(ui, x + w - bw - sz(8), y + sz(10), bw, hh - sz(26), confirm and T("UI_RVFCreator_sure", "Sure?") or T("UI_RVFCreator_delete", "Delete"), hover == del or confirm)
        end,
        hit = function(rx, _, w)
            if rx >= w - bw - sz(8) then return del end
            if rx >= w - 2 * bw - sz(14) and rx < w - bw - sz(14) then return code end
            if rx >= w - 3 * bw - sz(20) and rx < w - 2 * bw - sz(20) then return load end
        end,
    }
end

local PART_LABELS = { origin = "Origin", traits = "Traits", body = "Body", face = "Face and hair", clothes = "Clothes", kit = "Starting kit" }

function S.loadParts(screen)
    if not screen.loadParts then
        screen.loadParts = {}
        for _, g in ipairs(C.Presets.GROUPS) do screen.loadParts[g] = true end
    end
    return screen.loadParts
end

function S.loadPreset(screen, preset)
    local parts = S.loadParts(screen)
    local any = false
    for _ in pairs(parts) do any = true end
    if not any then
        screen:flash(T("UI_RVFCreator_pickParts", "Pick at least one part to load."))
        return
    end
    local skipped = C.Presets.apply(preset, parts)
    screen:syncNames()
    screen.drawer = false
    screen:changed()
    if #skipped > 0 then
        screen:flash(T("UI_RVFCreator_skipped", "Some parts aren't on this mod list and were left out: ") .. table.concat(skipped, ", "))
    else
        screen:flash(T("UI_RVFCreator_loaded", "Loaded %1.", preset.name), true)
    end
end

function S.copyCode(screen, preset)
    local code = C.Presets.toCode(preset or C.Presets.capture(screen:fullName()))
    Clipboard.setClipboard(code)
    screen:flash(T("UI_RVFCreator_codeCopied", "Share code copied. Paste it to a friend; they press Paste share code."), true)
end

function S.pasteCode(screen)
    local preset = C.Presets.fromCode(Clipboard.getClipboard())
    if not preset then
        screen:flash(T("UI_RVFCreator_codeBad", "The clipboard doesn't hold an RVF Creator share code."))
        return
    end
    S.loadPreset(screen, preset)
end

function S.saved(screen)
    local rows = {}
    local parts = S.loadParts(screen)
    local chips = {}
    for _, g in ipairs(C.Presets.GROUPS) do
        table.insert(chips, { key = "part:" .. g, label = T("UI_RVFCreator_part_" .. g, PART_LABELS[g]), on = parts[g],
            click = function() parts[g] = not parts[g] or nil; screen:rebuild() end })
    end
    table.insert(rows, W.header(T("UI_RVFCreator_loadWhat", "Load or paste these parts")))
    table.insert(rows, W.chips(chips))
    table.insert(rows, W.button(T("UI_RVFCreator_copyCode", "Copy share code"), function() S.copyCode(screen) end))
    table.insert(rows, W.button(T("UI_RVFCreator_pasteCode", "Paste share code"), function() S.pasteCode(screen) end))
    local first, last = M.name()
    local name = ((first or "") .. " " .. (last or "")):gsub("^%s+", ""):gsub("%s+$", "")
    table.insert(rows, W.note(T("UI_RVFCreator_presetNote", "Saves everything you picked under the character's name. Saving the same name again replaces it.")))
    table.insert(rows, W.button(T("UI_RVFCreator_saveAs", "Save as %1", name), function()
        if name == "" then return end
        if C.Presets.save(name) then screen:flash(T("UI_RVFCreator_saved", "Saved."), true) end
        screen:rebuild()
    end, true))
    local list = C.Presets.load()
    if #list == 0 then
        table.insert(rows, W.note(T("UI_RVFCreator_noPresets", "Nothing saved yet.")))
    else
        table.insert(rows, W.header(T("UI_RVFCreator_presets", "Saved characters"), tostring(#list)))
    end
    for _, p in ipairs(list) do table.insert(rows, presetRow(screen, p)) end
    return rows
end

local function countWorn()
    local n = 0
    for _, s in ipairs(M.clothingSlots()) do
        if s.current then n = n + 1 end
    end
    return n
end

local function faceName()
    if C.Face.usingFace() then
        local list = M.isFemale() and C.FaceKit.FACES.F or C.FaceKit.FACES.M
        local name = list[C.Face.get("face")] or ""
        return T("UI_RVFCreator_kitFace_" .. name, name)
    end
    if not L.available() then return "" end
    local name = L.face()
    for _, o in ipairs(L.faces()) do
        if o.name == name then return o.label end
    end
    return ""
end

S.steps = {
    { id = "origin", title = "UI_RVFCreator_stepOrigin", fallback = "Origin",
        status = function()
            local h, p = M.heritage(), M.profession()
            return (h and h.name or "") .. (p and ("  -  " .. p:getUIName()) or "")
        end,
        tabs = { { id = "heritage", title = "UI_RVFCreator_heritage", fallback = "Heritage", build = S.heritage },
            { id = "name", title = "UI_RVFCreator_identity", fallback = "Name and voice", build = S.identity, names = true },
            { id = "job", title = "UI_RVFCreator_job", fallback = "Job", build = S.job, search = true },
            { id = "ready", title = "UI_RVFCreator_ready", fallback = "Ready-made", build = S.archetypes } } },
    { id = "traits", title = "UI_RVFCreator_traits", fallback = "Traits",
        status = function() return T("UI_RVFCreator_picked", "%1 picked", #M.selectedTraits()) end,
        tabs = { { id = "all", title = "UI_RVFCreator_all", fallback = "All", build = traitsBuild("all"), search = true },
            { id = "good", title = "UI_RVFCreator_good", fallback = "Good", build = traitsBuild("good"), search = true },
            { id = "bad", title = "UI_RVFCreator_bad", fallback = "Bad", build = traitsBuild("bad"), search = true },
            { id = "yours", title = "UI_RVFCreator_yours", fallback = "Yours", build = traitsBuild("yours") } } },
    { id = "body", title = "UI_RVFCreator_stepBody", fallback = "Body",
        status = function() return (M.isFemale() and T("IGUI_char_Female", "Female") or T("IGUI_char_Male", "Male")) .. ", " .. S.buildLabel() end,
        tabs = { { id = "shape", title = "UI_RVFCreator_shape", fallback = "Body and skin", build = S.shape } } },
    { id = "face", title = "UI_RVFCreator_stepFace", fallback = "Face and hair", camera = "face",
        status = faceName,
        tabs = { { id = "kit", title = "UI_RVFCreator_ourFaces", fallback = "Our faces", build = S.faceKit },
            { id = "skin", title = "UI_RVFCreator_skinDetails", fallback = "Lines and scars", build = S.faceDetails },
            { id = "makeup", title = "UI_RVFCreator_makeupTab", fallback = "Makeup and marks", build = S.makeup },
            { id = "faces", title = "UI_RVFCreator_moreFaces", fallback = "More faces", build = S.faces },
            { id = "hair", title = "UI_characreation_hair", fallback = "Hair", build = S.hair, search = true },
            { id = "beard", title = "UI_characreation_beard", fallback = "Beard", build = S.beard, search = true, visible = function() return not M.isFemale() end },
            { id = "colour", title = "UI_RVFCreator_hairColour", fallback = "Hair colour", build = S.colour },
            { id = "details", title = "UI_RVFCreator_details", fallback = "Details", build = S.details, camera = "torso" } } },
    { id = "clothes", title = "UI_RVFCreator_clothes", fallback = "Clothes",
        status = function() return T("UI_RVFCreator_worn", "%1 pieces worn", countWorn()) end,
        tabs = { { id = "wearing", title = "UI_RVFCreator_wearingTab", fallback = "Wearing", build = S.wearing, search = true, spots = S.clothingSpots },
            { id = "outfits", title = "UI_RVFCreator_outfits", fallback = "Outfits", build = S.outfits, visible = function() return #M.outfits() > 0 end } } },
    { id = "kit", title = "UI_RVFCreator_stepKit", fallback = "Starting kit",
        status = function() return T("UI_RVFCreator_kitStatus", "%1 wounds, %2 implants", St.injuredCount(), #St.pickedImplants()) end,
        tabs = { { id = "injuries", title = "UI_RVFCreator_injuries", fallback = "Injuries", build = S.injuries, spots = S.injurySpots },
            { id = "implants", title = "UI_RVFCreator_implants", fallback = "Implants", build = S.implants, spots = S.implantSpots, search = true },
            { id = "pockets", title = "UI_RVFCreator_pockets", fallback = "Pockets", build = S.pockets, search = true },
            { id = "mood", title = "UI_RVFCreator_moodTab", fallback = "Mood", build = S.mood } } },
    { id = "review", title = "UI_RVFCreator_stepReview", fallback = "Review",
        status = function()
            return M.points() >= 0 and T("UI_RVFCreator_ready", "Ready to play") or T("UI_RVFCreator_overBudget", "Too many points")
        end,
        tabs = { { id = "review", title = "UI_RVFCreator_stepReview", fallback = "Review", build = S.review } } },
}

S.drawer = { id = "saved", title = "UI_RVFCreator_presets", fallback = "Saved characters", build = S.saved }

function S.visibleTabs(step)
    local out = {}
    for _, tab in ipairs(step.tabs) do
        if not tab.visible or tab.visible() then table.insert(out, tab) end
    end
    return out
end

return S
