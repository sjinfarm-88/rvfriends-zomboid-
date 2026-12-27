require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Looks"
require "RVFCreator/Body"
require "RVFCreator/Start"

local C = RVFCreator
local M = C.Model
local L = C.Looks
local P = {}
C.Presets = P

P.FILE = "RVFCreator_presets.txt"

local function id(obj)
    return tostring(obj)
end

local function clean(text)
    return (tostring(text or ""):gsub("[\t\r\n|~,=]", " "))
end

function P.names()
    local first, last = M.name()
    return clean(first), clean(last)
end

function P.capture(name)
    local first, last = P.names()
    local voice, pitch = M.voice()
    local color = M.hairColor() or { r = 0.3, g = 0.2, b = 0.1 }
    local looks = M.looks()
    local traits = {}
    for _, def in ipairs(M.selectedTraits()) do
        if not def:isFree() and not M.isHeritage(def) and not M.isGranted(def) then table.insert(traits, id(def:getType())) end
    end
    local clothes = {}
    for _, slot in ipairs(M.clothingSlots()) do
        local item = M.wornAt(slot.loc)
        if item then
            local _, texture = M.textureChoices(slot.loc)
            local tint = item:getVisual():getTint(item:getClothingItem())
            table.insert(clothes, table.concat({ slot.loc, item:getFullType(), tostring(texture or 0),
                string.format("%.3f", tint:getRedFloat()), string.format("%.3f", tint:getGreenFloat()), string.format("%.3f", tint:getBlueFloat()),
                clean(item:getVisual():getDecal(item:getClothingItem()) or "") }, "~"))
        end
    end
    local heritage = M.heritage()
    local spn = L.state() or {}
    local prof = M.profession()
    local out = {
        name = clean(name),
        heritage = heritage and heritage.id or "human",
        job = prof and id(prof:getType()) or "",
        traits = table.concat(traits, ","),
        female = M.isFemale() and "1" or "0",
        first = first, last = last,
        voice = tostring(voice), pitch = tostring(pitch),
        skin = tostring(M.skinIndex()),
        tone = C.Tones and C.Tones.saved() or "",
        height = C.Height and C.Height.choice() or "",
        hair = M.hair(), beard = M.beard(),
        hairColor = string.format("%.3f,%.3f,%.3f", color.r, color.g, color.b),
        chestHair = looks.chestHair and "1" or "0",
        hairStubble = looks.hairStubble and "1" or "0",
        beardStubble = looks.beardStubble and "1" or "0",
        face = spn.face or "",
        details = table.concat(spn.details or {}, ","),
        faceKit = C.Face and C.Face.encode(C.Face.look) or "",
        clothes = table.concat(clothes, "|"),
        body = C.Body and C.Body.saved() or "",
        head = C.Body and C.Body.head or "",
    }
    for k, v in pairs(C.Start.serialize()) do out[k] = v end
    return out
end

local ORDER = { "name", "heritage", "job", "traits", "female", "first", "last", "voice", "pitch", "skin", "tone", "height", "hair", "beard",
    "hairColor", "chestHair", "hairStubble", "beardStubble", "face", "details", "faceKit", "clothes", "body", "head",
    "kitImplants", "kitInjuries", "kitPockets", "kitMood" }

P.GROUPS = { "origin", "traits", "body", "face", "clothes", "kit" }

function P.encode(preset)
    local parts = {}
    for _, k in ipairs(ORDER) do table.insert(parts, k .. "=" .. tostring(preset[k] or "")) end
    return table.concat(parts, "\t")
end

function P.decode(line)
    local preset = {}
    for pair in string.gmatch(line, "[^\t]+") do
        local k, v = pair:match("^([%w]+)=(.*)$")
        if k then preset[k] = v end
    end
    return preset.name and preset.name ~= "" and preset or nil
end

local function split(text, sep)
    local out = {}
    for part in string.gmatch(text or "", "[^" .. sep .. "]+") do table.insert(out, part) end
    return out
end

local function storage()
    if not getModStorage then return nil end
    local ok, store = pcall(getModStorage)
    return ok and store or nil
end

local function openReader()
    local store = storage()
    if store then
        local ok, reader = pcall(store.reader, store, P.FILE)
        if ok and reader then return reader end
    end
end

local function openWriter()
    local store = storage()
    if store then
        local ok, writer = pcall(store.writer, store, P.FILE)
        if ok and writer then return writer end
    end
end

function P.load()
    local out = {}
    local reader = openReader()
    if not reader then return out end
    local line = reader:readLine()
    while line do
        local preset = P.decode(line)
        if preset then table.insert(out, preset) end
        line = reader:readLine()
    end
    reader:close()
    return out
end

function P.saveAll(list)
    local writer = openWriter()
    if not writer then return false end
    for _, preset in ipairs(list) do writer:write(P.encode(preset) .. "\n") end
    writer:close()
    return true
end

function P.save(name)
    local list = P.load()
    local preset = P.capture(name)
    for i = #list, 1, -1 do
        if list[i].name == preset.name then table.remove(list, i) end
    end
    table.insert(list, preset)
    return P.saveAll(list)
end

function P.delete(name)
    local list = P.load()
    for i = #list, 1, -1 do
        if list[i].name == name then table.remove(list, i) end
    end
    return P.saveAll(list)
end

local function sameId(a, b)
    a, b = tostring(a):lower(), tostring(b):lower()
    return a == b or (a:match(":(.+)$") or a) == (b:match(":(.+)$") or b)
end

local function findBy(listFn, key)
    for _, def in ipairs(listFn()) do
        if id(def:getType()) == key then return def end
    end
    for _, def in ipairs(listFn()) do
        if sameId(def:getType(), key) then return def end
    end
end
P.findBy = findBy

local function traitDefs()
    local out = {}
    local all = CharacterTraitDefinition.getTraits()
    for i = 0, all:size() - 1 do table.insert(out, all:get(i)) end
    return out
end

function P.apply(preset, parts)
    local skipped = {}
    local want = parts or {}
    if not parts then
        for _, g in ipairs(P.GROUPS) do want[g] = true end
    end
    if want.body then M.setFemale(preset.female == "1") end
    if want.origin or want.job then
        local job = findBy(M.professions, preset.job)
        if job then M.setProfession(job) elseif preset.job ~= "" then table.insert(skipped, preset.job) end
    end
    if want.origin or want.people then
        for _, h in ipairs(M.heritages()) do
            if h.id == preset.heritage then M.setHeritage(h) end
        end
    end
    if want.traits then
        for _, def in ipairs(M.selectedTraits()) do
            if not def:isFree() and not M.isHeritage(def) and not M.isGranted(def) then M.removeTrait(def) end
        end
        for _, key in ipairs(split(preset.traits, ",")) do
            local def = findBy(traitDefs, key)
            if not def or not M.addTrait(def) then table.insert(skipped, key) end
        end
    end
    if want.body then
        M.setName(preset.first, preset.last)
        M.setVoice(tonumber(preset.voice), tonumber(preset.pitch))
        if tonumber(preset.skin) then M.setSkin(tonumber(preset.skin)) end
        if C.Tones and preset.tone and preset.tone ~= "" then C.Tones.restore(preset.tone) end
        if C.Height and preset.height then C.Height.restore(preset.height) end
        if C.Body and preset.body == "auto" then
            C.Body.setAuto()
        elseif C.Body and preset.body and preset.body ~= "" then
            if preset.body == C.Body.GAME or C.Body.exists(preset.body) then C.Body.set(preset.body) else table.insert(skipped, preset.body) end
        end
    end
    if want.clothes then P.applyClothes(preset, skipped) end
    if want.face then
        P.applyFace(preset)
        if C.Body then C.Body.setHead(preset.head ~= "" and preset.head or nil) end
    end
    if want.kit then C.Start.restore(preset) end
    return skipped
end

function P.applyFace(preset)
    if preset.hair then M.setHair(preset.hair) end
    if preset.beard and not M.isFemale() then M.setBeard(preset.beard) end
    local c = split(preset.hairColor, ",")
    if #c == 3 then M.setHairColor({ r = tonumber(c[1]), g = tonumber(c[2]), b = tonumber(c[3]) }) end
    for _, k in ipairs({ "hairStubble", "beardStubble", "chestHair" }) do
        if k == "hairStubble" or not M.isFemale() then M.setLook(k, preset[k] == "1") end
    end
    L.restore({ face = preset.face ~= "" and preset.face or nil, details = split(preset.details, ",") })
    if C.Face then C.Face.restore(preset.faceKit) end
end

function P.applyClothes(preset, skipped)
    for _, slot in ipairs(M.clothingSlots()) do
        local choices = M.clothingChoices(slot.loc)
        if choices[1] and choices[1].type == nil then M.setClothing(slot.loc, 1) end
    end
    for _, entry in ipairs(split(preset.clothes, "|")) do
        local f = split(entry, "~")
        local placed = C.Looks.isPaintSlot(f[1])
        for _, choice in ipairs(M.clothingChoices(f[1])) do
            if not placed and choice.type == f[2] then
                M.setClothing(f[1], choice.index)
                M.setTexture(f[1], tonumber(f[3]) or 0)
                if M.canTint(f[1]) and f[6] then M.setTint(f[1], { r = tonumber(f[4]), g = tonumber(f[5]), b = tonumber(f[6]) }) end
                if f[7] and f[7] ~= "" and f[7] ~= " " then M.setDecal(f[1], f[7]) end
                placed = true
            end
        end
        if not placed then table.insert(skipped, f[2] or entry) end
    end
end

function P.findJob(key)
    return findBy(M.professions, key)
end

function P.findTrait(key)
    return findBy(traitDefs, key)
end

function P.applyArchetype(a)
    local skipped = {}
    local job = P.findJob(a.job)
    if job then M.setProfession(job) else table.insert(skipped, a.job) end
    for _, def in ipairs(M.selectedTraits()) do
        if not def:isFree() and not M.isHeritage(def) and not M.isGranted(def) then M.removeTrait(def) end
    end
    for _, key in ipairs(a.traits) do
        local def = P.findTrait(key)
        if not def or not M.addTrait(def) then table.insert(skipped, key) end
    end
    for _, o in ipairs(M.namedOutfits()) do
        if o.id == a.outfit then M.setOutfit(o.index) end
    end
    if a.mood then C.Start.choice.mood = a.mood end
    return skipped
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
P.CODE_PREFIX = "RVF1."

local function ascii(text)
    return (text:gsub(".", function(ch)
        local b = string.byte(ch)
        if b == 37 or b > 126 then return string.format("%%%04x", b) end
    end))
end

local function unascii(text)
    return (text:gsub("%%(%x%x%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

function P.toCode(preset)
    local bytes = ascii(P.encode(preset))
    local out = {}
    for i = 1, #bytes, 3 do
        local a, b, c = string.byte(bytes, i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local chars = 2 + (b and 1 or 0) + (c and 1 or 0)
        for k = 1, chars do
            local v = math.floor(n / 64 ^ (4 - k)) % 64
            table.insert(out, B64:sub(v + 1, v + 1))
        end
    end
    return P.CODE_PREFIX .. table.concat(out)
end

function P.fromCode(code)
    local body = tostring(code or ""):gsub("%s", ""):match("^" .. P.CODE_PREFIX:gsub("%.", "%%.") .. "([%w%-_]+)$")
    if not body then return nil end
    local out = {}
    for i = 1, #body, 4 do
        local chunk = body:sub(i, i + 3)
        local n = 0
        for k = 1, 4 do
            local ch = chunk:sub(k, k)
            local v = ch ~= "" and (B64:find(ch, 1, true) - 1) or 0
            n = n * 64 + v
        end
        local bytes = #chunk - 1
        for k = 1, bytes do table.insert(out, string.char(math.floor(n / 256 ^ (3 - k)) % 256)) end
    end
    return P.decode(unascii(table.concat(out)))
end

return P
