require "RVFBody/Blades"
require "RVFBody_Client"

local B = RVFBody
local W = { bearers = {}, loaded = {} }
B.Blade = W

local STEP_MS, SCAN_MS, BLINK_MS = 110, 330, 700
local SEEN_FROM = 40
local FLOOR_TILES = 3
local HOLD_TILES = 0.6
local GLOW_TILES, GLOW_STRENGTH, GLOW_LEVELS = 5, 0.9, 12
local HUM_EVERY_MS = 20000
local NEAR_AGAIN = 8

local nextStep, nextScan = 0, 0

function W.range()
    return math.max(B.BLADE_FULL_AT + 1, B.sandbox("BladeRange", 16))
end

local function warningBlade(player)
    if player:isDead() or player:getVehicle() then return nil end
    local main, off = player:getPrimaryHandItem(), player:getSecondaryHandItem()
    if B.bladeWarns(main) then return main end
    if off ~= main and B.bladeWarns(off) then return off end
    return nil
end

local function showStars(player, item, lit)
    local model = B.bladeModel(B.bladeOf(item), lit)
    if item:getWeaponSprite() == model then return end
    item:setWeaponSprite(model)
    player:resetEquippedHandsModels()
end

-- A model that is still loading is not drawn, so every stage is loaded when the blade is first drawn
local function loadStages(blade)
    if W.loaded[blade.model] then return end
    W.loaded[blade.model] = true
    W.scene = W.scene or UI3DScene.new({})
    for lit = 1, blade.stars do
        local model = B.bladeModel(blade, lit)
        W.scene:fromLua2("createModel", model, model)
    end
end

-- The light a hand-held item gives, as a lit lantern does; our Java part gives it the blade's colour
local function glow(bearer, power)
    if not RVFBody_lightColour then return end
    local level = math.floor(power * GLOW_LEVELS + 0.5)
    if bearer.level == level then return end
    bearer.level = level
    bearer.item:setLightDistance(level > 0 and GLOW_TILES or 0)
    bearer.item:setLightStrength(level / GLOW_LEVELS * GLOW_STRENGTH)
end

function W.douse(player)
    local bearer = W.bearers[player]
    if not bearer then return end
    W.bearers[player] = nil
    glow(bearer, 0)
    showStars(player, bearer.item, 0)
end

local function hum(player, bearer, sound, now)
    if not player:isLocalPlayer() or not B.sandboxOn("BladeHum") then return end
    if now - (bearer.hums[sound] or -HUM_EVERY_MS) < HUM_EVERY_MS then return end
    bearer.hums[sound] = now
    player:playSoundLocal(sound)
end

local function playersInView()
    local out = {}
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p then table.insert(out, p) end
    end
    local me, online = out[1], not B.isSingle() and getOnlinePlayers()
    for i = 0, (me and online and online:size() or 0) - 1 do
        local p = online:get(i)
        if p and not p:isLocalPlayer() and p:DistTo(me) <= SEEN_FROM then table.insert(out, p) end
    end
    return out
end

local function findBearers()
    local found = {}
    if B.sandboxOn("BladeLight") then
        for _, p in ipairs(playersInView()) do
            local item = warningBlade(p)
            if item then found[p] = item end
        end
    end
    local gone = {}
    for p, bearer in pairs(W.bearers) do
        if found[p] ~= bearer.item then table.insert(gone, p) end
    end
    for _, p in ipairs(gone) do W.douse(p) end
    for p, item in pairs(found) do
        if not W.bearers[p] then
            local blade = B.bladeOf(item)
            loadStages(blade)
            if RVFBody_lightColour then RVFBody_lightColour(item:getFullType(), blade.colour[1], blade.colour[2], blade.colour[3]) end
            showStars(p, item, 0)
            W.bearers[p] = { item = item, blade = blade, lit = 0, want = 0, hums = {} }
        end
    end
end

local function measure(range)
    local watch = {}
    for p, bearer in pairs(W.bearers) do
        bearer.near, bearer.hunted = nil, false
        table.insert(watch, { player = p, bearer = bearer, x = p:getX(), y = p:getY(), z = p:getZ() })
    end
    local zombies = getCell():getZombieList()
    for i = 0, (zombies and zombies:size() or 0) - 1 do
        local zombie = zombies:get(i)
        local x, y, z = zombie:getX(), zombie:getY(), zombie:getZ()
        for _, w in ipairs(watch) do
            local dx, dy, dz = x - w.x, y - w.y, (z - w.z) * FLOOR_TILES
            local d = dx * dx + dy * dy + dz * dz
            if d <= range * range and not zombie:isDead() then
                if not w.bearer.near or d < w.bearer.near then w.bearer.near = d end
                if zombie:getTarget() == w.player then w.bearer.hunted = true end
            end
        end
    end
end

local function judge(player, bearer, range, now)
    local d = bearer.near and math.sqrt(bearer.near)
    local want = B.starsLit(bearer.blade, d, range)
    if want < bearer.want then
        want = math.min(bearer.want, B.starsLit(bearer.blade, d and math.max(0, d - HOLD_TILES), range))
    end
    if want > 0 and bearer.want == 0 then hum(player, bearer, "RVFBodyBladeWakes", now) end
    if d and d <= B.BLADE_FULL_AT and not bearer.close then
        bearer.close = true
        hum(player, bearer, "RVFBodyBladeWarns", now)
    elseif not d or d > NEAR_AGAIN then
        bearer.close = false
    end
    bearer.want = want
end

local function step(player, bearer, now)
    if bearer.lit < bearer.want then
        bearer.lit = bearer.lit + 1
    elseif bearer.lit > bearer.want then
        bearer.lit = bearer.lit - 1
    end
    local shown, power = bearer.lit, bearer.lit / bearer.blade.stars
    if bearer.hunted and bearer.lit > 0 and bearer.lit == bearer.want then
        local low = math.floor(now / BLINK_MS) % 2 == 1
        if low then shown, power = shown - 1, power * 0.65 end
    end
    showStars(player, bearer.item, shown)
    glow(bearer, power)
end

function W.update(now)
    if now < nextStep then return end
    nextStep = now + STEP_MS
    if now >= nextScan then
        nextScan = now + SCAN_MS
        findBearers()
        if table.isempty(W.bearers) then return end
        local range = W.range()
        measure(range)
        for p, bearer in pairs(W.bearers) do judge(p, bearer, range, now) end
    end
    for p, bearer in pairs(W.bearers) do step(p, bearer, now) end
end

local function onEquip(player)
    local bearer = W.bearers[player]
    if bearer and player:getPrimaryHandItem() ~= bearer.item and player:getSecondaryHandItem() ~= bearer.item then W.douse(player) end
end

-- The game saves the model shown with the weapon, so a blade saved while lit starts dark again
local function onCreatePlayer(_, player)
    if not player then return end
    for _, item in ipairs({ player:getPrimaryHandItem() or false, player:getSecondaryHandItem() or false }) do
        if item and B.bladeOf(item) then showStars(player, item, 0) end
    end
end

Events.OnTick.Add(function() W.update(getTimestampMs()) end)
Events.OnEquipPrimary.Add(onEquip)
Events.OnEquipSecondary.Add(onEquip)
Events.OnPlayerDeath.Add(W.douse)
Events.OnCreatePlayer.Add(onCreatePlayer)
