require "RVFCreator/Core"
require "RVFCreator/Kit"

local C = RVFCreator
local K = C.Kit
local St = {}
C.Start = St

St.WAIT_TICKS = 90

function St.reset()
    St.choice = { implants = {}, injuries = {}, pockets = {}, mood = "rested" }
end
St.reset()

local function body()
    return RVFBody and RVFBody.implants and RVFBody.canStartWith and RVFBody
end

local function heritageId()
    local h = C.Model and C.Model.heritage()
    return h and h.id or "human"
end

function St.implantsOn()
    local B = body()
    if not B then return false end
    local sv = SandboxVars and SandboxVars.RVFBody
    return not (sv and sv.StartingImplants == false)
end

function St.implants()
    local out = {}
    local B = body()
    if not B then return out end
    local h = heritageId()
    for fullType, def in pairs(B.implants) do
        if B.canStartWith(h, fullType) then
            table.insert(out, { type = fullType, slot = def.slot, load = def.load or 0, kind = def.kind,
                label = getItemNameFromFullType(fullType) or fullType, picked = St.choice.implants[fullType] == true })
        end
    end
    table.sort(out, function(a, b)
        if a.slot ~= b.slot then return tostring(a.slot) < tostring(b.slot) end
        return a.label < b.label
    end)
    return out
end

function St.pickedImplants()
    local out = {}
    for _, i in ipairs(St.implants()) do
        if i.picked then table.insert(out, i) end
    end
    return out
end

function St.implantCost()
    local cost = 0
    for _, i in ipairs(St.pickedImplants()) do cost = cost + i.load end
    return cost
end

function St.capacity()
    local fitness, strength = 5, 5
    local _, prof = C.Model.screens()
    for _, row in ipairs(prof and prof.listboxXpBoost and prof.listboxXpBoost.items or {}) do
        if row.item.perk == Perks.Fitness then fitness = row.item.level end
        if row.item.perk == Perks.Strength then strength = row.item.level end
    end
    return 2 * (fitness + strength)
end

local function putIn(fullType)
    local picked, implants = St.choice.implants, body().implants
    for other in pairs(picked) do
        if implants[other] and implants[other].slot == implants[fullType].slot then picked[other] = nil end
    end
    picked[fullType] = true
end

function St.toggleImplant(fullType)
    local picked = St.choice.implants
    if picked[fullType] then
        picked[fullType] = nil
        return true
    end
    local B = body()
    local def = B and B.implants[fullType]
    if not def then return false end
    if St.implantCost() + (def.load or 0) > St.capacity() then return false, "capacity" end
    putIn(fullType)
    return true
end

function St.injury(index)
    return St.choice.injuries[index] or {}
end

function St.toggleInjury(index, key)
    local state = St.choice.injuries[index] or {}
    state[key] = not state[key] or nil
    if not state.deep then state.stitch = nil end
    if not state.fracture then state.splint = nil end
    if not (state.scratch or state.cut or state.deep or state.burn) then state.bandage = nil end
    local any = false
    for _ in pairs(state) do any = true end
    St.choice.injuries[index] = any and state or nil
end

function St.injuredCount()
    local n = 0
    for _ in pairs(St.choice.injuries) do n = n + 1 end
    return n
end

St.HANDY = { "Base.LighterDisposable", "Base.Matches", "Base.Bandage", "Base.Bandaid", "Base.AlcoholWipes", "Base.Pills",
    "Base.PillsBeta", "Base.PillsVitamins", "Base.Needle", "Base.Thread", "Base.KnifePocket", "Base.PenLight",
    "Base.Battery", "Base.CompassDirectional", "Base.Whistle", "Base.Tweezers", "Base.Notepad", "Base.Pen",
    "Base.Pencil", "Base.CigarettePack", "Base.Chocolate", "Base.Crisps", "Base.Gum", "Base.MintCandy",
    "Base.Comb", "Base.Razor", "Base.Paperclip", "Base.Tissue", "Base.Harmonica" }

local catalogue

function St.searchItems(text, limit)
    if not catalogue then
        catalogue = {}
        local all = getScriptManager():getAllItems()
        for i = 0, all:size() - 1 do
            local script = all:get(i)
            local fullType = script:getFullName()
            local _, weight = K.pocketItem(fullType)
            if weight then
                table.insert(catalogue, { type = fullType, label = script:getDisplayName() or fullType, weight = weight,
                    key = string.lower(script:getDisplayName() or fullType) })
            end
        end
        table.sort(catalogue, function(a, b) return a.key < b.key end)
    end
    local out = {}
    local needle = string.lower(text or "")
    if #needle < 2 then return out end
    for _, entry in ipairs(catalogue) do
        if string.find(entry.key, needle, 1, true) then
            table.insert(out, entry)
            if #out >= (limit or 30) then break end
        end
    end
    return out
end

function St.handyItems()
    local out = {}
    for _, fullType in ipairs(St.HANDY) do
        local script, weight = K.pocketItem(fullType)
        if script then table.insert(out, { type = fullType, label = script:getDisplayName() or fullType, weight = weight }) end
    end
    return out
end

function St.pocketWeight()
    local total = 0
    for fullType, n in pairs(St.choice.pockets) do
        local _, weight = K.pocketItem(fullType)
        total = total + (weight or 0) * n
    end
    return total
end

function St.addPocket(fullType, step)
    local _, weight = K.pocketItem(fullType)
    if not weight then return false end
    local n = (St.choice.pockets[fullType] or 0) + step
    if step > 0 and St.pocketWeight() + weight * step > K.option("PocketWeight", 0.5) + 0.0001 then return false end
    St.choice.pockets[fullType] = n > 0 and n or nil
    return true
end

function St.pocketList()
    local out = {}
    for fullType, n in pairs(St.choice.pockets) do
        table.insert(out, { type = fullType, count = n, label = getItemNameFromFullType(fullType) or fullType })
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

local function sortedKeys(t)
    local out = {}
    for k in pairs(t) do table.insert(out, k) end
    table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
    return out
end

function St.serialize()
    local c = St.choice
    local injuries = {}
    for _, index in ipairs(sortedKeys(c.injuries)) do
        table.insert(injuries, tostring(index) .. ":" .. table.concat(sortedKeys(c.injuries[index]), "+"))
    end
    local pockets = {}
    for _, fullType in ipairs(sortedKeys(c.pockets)) do table.insert(pockets, fullType .. "*" .. c.pockets[fullType]) end
    return {
        kitImplants = table.concat(sortedKeys(c.implants), ","),
        kitInjuries = table.concat(injuries, ";"),
        kitPockets = table.concat(pockets, ","),
        kitMood = c.mood or "",
    }
end

function St.restore(fields)
    St.reset()
    for entry in string.gmatch(fields.kitInjuries or "", "[^;]+") do
        local index, keys = entry:match("^(%d+):(.+)$")
        if index then
            local state = {}
            for key in string.gmatch(keys, "[^+]+") do state[key] = true end
            St.choice.injuries[tonumber(index)] = state
        end
    end
    for entry in string.gmatch(fields.kitPockets or "", "[^,]+") do
        local fullType, n = entry:match("^(.+)%*(%d+)$")
        if fullType then St.addPocket(fullType, tonumber(n)) end
    end
    local B = body()
    for fullType in string.gmatch(fields.kitImplants or "", "[^,]+") do
        if B and B.implants[fullType] then putIn(fullType) end
    end
    for _, m in ipairs(K.MOODS) do
        if m.id == fields.kitMood then St.choice.mood = m.id end
    end
end

function St.payload()
    local injuries = {}
    for index, state in pairs(St.choice.injuries) do injuries[tostring(index)] = state end
    return { injuries = injuries, pockets = St.choice.pockets, mood = St.choice.mood }
end

function St.commit()
    local types = {}
    if St.implantsOn() then
        for _, i in ipairs(St.pickedImplants()) do table.insert(types, i.type) end
    end
    local look = C.Body and C.Body.look()
    if not look and C.Body and C.Body.available() then look = { body = C.Body.GAME } end
    local skin = C.Tones and C.Tones.saved()
    if skin then
        look = look or {}
        look.skin = skin
    end
    local height = C.Height and C.Height.saved()
    if height then
        look = look or {}
        look.height = height
    end
    local face = C.Face and C.Face.using() and C.Face.look or nil
    St.pending = { kit = St.payload(), implants = types, look = look, face = face }
end

function St.commitImplants()
    if St.pending then return end
    local types = {}
    if St.implantsOn() then
        for _, i in ipairs(St.pickedImplants()) do table.insert(types, i.type) end
    end
    St.choice.implants = {}
    if #types > 0 then St.pending = { implants = types } end
end

local waited

local function send()
    waited = waited + 1
    if waited < St.WAIT_TICKS then return end
    Events.OnTick.Remove(send)
    waited = nil
    local player = getSpecificPlayer(0)
    local pending = St.pending
    St.pending = nil
    if not player or not pending then return end
    if pending.kit then sendClientCommand(player, K.MODULE, "startKit", pending.kit) end
    if pending.face then sendClientCommand(player, K.MODULE, "face", { start = true, look = pending.face }) end
    local client = RVFBody and RVFBody.Client
    if pending.look and client and client.setLook then client.setLook(player, pending.look) end
    if #pending.implants > 0 then sendClientCommand(player, "RVFBody", "startImplants", { types = pending.implants }) end
end

function St.onGameStart()
    local player = getSpecificPlayer(0)
    if waited or not St.pending or not player or player:getHoursSurvived() > K.START_HOURS then return end
    waited = 0
    Events.OnTick.Add(send)
end

function St.onCreatePlayer(index)
    if index == 0 then St.onGameStart() end
end

Events.OnGameStart.Add(St.onGameStart)
Events.OnCreatePlayer.Add(St.onCreatePlayer)

return St
