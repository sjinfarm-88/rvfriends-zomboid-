require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Looks"
require "RVFCreator/Body"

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

function P.capture(name)
    local first, last = M.name()
    local voice, pitch = M.voice()
    local color = M.hairColor() or { r = 0.3, g = 0.2, b = 0.1 }
    local looks = M.looks()
    local traits = {}
    for _, def in ipairs(M.selectedTraits()) do
        if not def:isFree() and not M.isHeritage(def) then table.insert(traits, id(def:getType())) end
    end
    local clothes = {}
    for _, slot in ipairs(M.clothingSlots()) do
        local item = M.wornAt(slot.loc)
        if item then
            local _, texture = M.textureChoices(slot.loc)
            local tint = item:getVisual():getTint(item:getClothingItem())
            table.insert(clothes, table.concat({ slot.loc, item:getFullType(), tostring(texture or 0),
                string.format("%.3f", tint:getRedFloat()), string.format("%.3f", tint:getGreenFloat()), string.format("%.3f", tint:getBlueFloat()) }, "~"))
        end
    end
    local heritage = M.heritage()
    local spn = L.state() or {}
    local prof = M.profession()
    return {
        name = clean(name),
        heritage = heritage and heritage.id or "human",
        job = prof and id(prof:getType()) or "",
        traits = table.concat(traits, ","),
        female = M.isFemale() and "1" or "0",
        first = clean(first), last = clean(last),
        voice = tostring(voice), pitch = tostring(pitch),
        skin = tostring(M.skinIndex()),
        hair = M.hair(), beard = M.beard(),
        hairColor = string.format("%.3f,%.3f,%.3f", color.r, color.g, color.b),
        chestHair = looks.chestHair and "1" or "0",
        hairStubble = looks.hairStubble and "1" or "0",
        beardStubble = looks.beardStubble and "1" or "0",
        face = spn.face or "",
        details = table.concat(spn.details or {}, ","),
        clothes = table.concat(clothes, "|"),
        body = C.Body and C.Body.choice or "",
    }
end

local ORDER = { "name", "heritage", "job", "traits", "female", "first", "last", "voice", "pitch", "skin", "hair", "beard",
    "hairColor", "chestHair", "hairStubble", "beardStubble", "face", "details", "clothes", "body" }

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
    return getFileReader(P.FILE, true)
end

local function openWriter()
    local store = storage()
    if store then
        local ok, writer = pcall(store.writer, store, P.FILE)
        if ok and writer then return writer end
    end
    return getFileWriter(P.FILE, true, false)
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

local function findBy(listFn, key)
    for _, def in ipairs(listFn()) do
        if id(def:getType()) == key then return def end
    end
end

local function traitDefs()
    local out = {}
    local all = CharacterTraitDefinition.getTraits()
    for i = 0, all:size() - 1 do table.insert(out, all:get(i)) end
    return out
end

function P.apply(preset)
    local skipped = {}
    M.setFemale(preset.female == "1")
    local job = findBy(M.professions, preset.job)
    if job then M.setProfession(job) elseif preset.job ~= "" then table.insert(skipped, preset.job) end
    for _, h in ipairs(M.heritages()) do
        if h.id == preset.heritage then M.setHeritage(h) end
    end
    for _, def in ipairs(M.selectedTraits()) do
        if not def:isFree() and not M.isHeritage(def) then M.removeTrait(def) end
    end
    for _, key in ipairs(split(preset.traits, ",")) do
        local def = findBy(traitDefs, key)
        if not def or not M.addTrait(def) then table.insert(skipped, key) end
    end
    M.setName(preset.first, preset.last)
    M.setVoice(tonumber(preset.voice), tonumber(preset.pitch))
    if tonumber(preset.skin) then M.setSkin(tonumber(preset.skin)) end
    if preset.hair then M.setHair(preset.hair) end
    if preset.beard and not M.isFemale() then M.setBeard(preset.beard) end
    local c = split(preset.hairColor, ",")
    if #c == 3 then M.setHairColor({ r = tonumber(c[1]), g = tonumber(c[2]), b = tonumber(c[3]) }) end
    for _, k in ipairs({ "hairStubble", "beardStubble", "chestHair" }) do
        if k == "hairStubble" or not M.isFemale() then M.setLook(k, preset[k] == "1") end
    end
    if C.Body and preset.body and preset.body ~= "" then
        if preset.body == C.Body.GAME or C.Body.exists(preset.body) then C.Body.set(preset.body) else table.insert(skipped, preset.body) end
    end
    L.restore({ face = preset.face ~= "" and preset.face or nil, details = split(preset.details, ",") })
    for _, slot in ipairs(M.clothingSlots()) do
        local choices = M.clothingChoices(slot.loc)
        if choices[1] and choices[1].type == nil then M.setClothing(slot.loc, 1) end
    end
    for _, entry in ipairs(split(preset.clothes, "|")) do
        local f = split(entry, "~")
        local placed = false
        for _, choice in ipairs(M.clothingChoices(f[1])) do
            if choice.type == f[2] then
                M.setClothing(f[1], choice.index)
                M.setTexture(f[1], tonumber(f[3]) or 0)
                if M.canTint(f[1]) and f[6] then M.setTint(f[1], { r = tonumber(f[4]), g = tonumber(f[5]), b = tonumber(f[6]) }) end
                placed = true
            end
        end
        if not placed then table.insert(skipped, f[2] or entry) end
    end
    return skipped
end

return P
