local G = dofile("tools/lua-tests/game.lua")
next = nil
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end

local MEDIA = "mods/Body/RVFBody/42/media/"
local loaded = { ["TimedActions/RVFBodySurgery"] = true, ["TimedActions/RVFBodyDissect"] = true }
function require(name)
    if loaded[name] == nil then
        loaded[name] = dofile(MEDIA .. "lua/" .. (name == "RVFBody_Client" and "client/" or "shared/") .. name .. ".lua") or true
    end
    return loaded[name]
end
local function read(path)
    local file = io.open(MEDIA .. path)
    local text = file and file:read("*a")
    if file then file:close() end
    return text
end

ISUIElement = { derive = function() return {} end }
SandboxVars = { RVFBody = {} }
function getText(key) return key end
function getItemNameFromFullType(id) return id end
function instanceof(_, class) return class == "HandWeapon" end
local now = 1000000
function getTimestampMs() return now end

local built = {}
UI3DScene = { new = function() return { fromLua2 = function(_, what, id, model)
    assert(what == "createModel" and not built[id], "the scene refuses the same model twice")
    built[id] = model
end } end }

local colours = {}
function RVFBody_lightColour(itemType, r, g, b) colours[itemType] = { r, g, b } end
local zombies = {}
function G.cell:getZombieList() return G.list(zombies) end
local function zombie(x, y, target)
    local z = { x = x, y = y, z = 0, dead = false }
    function z:getX() return self.x end
    function z:getY() return self.y end
    function z:getZ() return self.z end
    function z:isDead() return self.dead end
    function z:getTarget() return target end
    zombies[#zombies + 1] = z
    return z
end

local function weapon(kind, grade)
    local it = { type = "RVFBody.Elven" .. kind, sprite = "RVFBody.RVFElven" .. kind, md = { rvfGrade = grade } }
    function it:getFullType() return self.type end
    function it:getModData() return self.md end
    function it:getWeaponSprite() return self.sprite end
    function it:setWeaponSprite(v) self.sprite = v end
    function it:setLightStrength(v) self.strength, self.changes = v, (self.changes or 0) + 1 end
    function it:setLightDistance(v) self.tiles = v end
    return it
end
local function player(id, x, y, here)
    local p = { x = x, y = y, z = 0, resets = 0, heard = {}, here = here }
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return self.z end
    function p:isDead() return self.dead == true end
    function p:getVehicle() return self.vehicle end
    function p:getPrimaryHandItem() return self.main end
    function p:getSecondaryHandItem() return self.off end
    function p:resetEquippedHandsModels() self.resets = self.resets + 1 end
    function p:isLocalPlayer() return self.here end
    function p:playSoundLocal(sound) self.heard[#self.heard + 1] = sound end
    function p:getUsername() return id end
    function p:getInventory() end
    function p:DistTo(o) return math.sqrt((self.x - o.x) ^ 2 + (self.y - o.y) ^ 2) end
    return p
end

require "RVFBody_Client"
dofile(MEDIA .. "lua/client/RVFBody_Blade.lua")
local B = RVFBody
local function run(ms)
    for _ = 1, math.floor(ms / 33) do
        now = now + 33
        B.Blade.update(now)
    end
end
local function lit(item) return tonumber(item.sprite:match("_(%d+)$") or 0) end
local function dark(item) return lit(item) == 0 and (item.strength or 0) == 0 end

for kind, stars in pairs(B.BLADE_STARS) do
    local mesh, scripts = "rvfelven" .. kind:lower(), read("scripts/rvfbody_elven_light.txt")
    local whole = read("models_X/weapons/" .. mesh .. ".x") ~= nil and not read("models_X/weapons/" .. mesh .. "_" .. (stars + 1) .. ".x")
    for look in pairs(B.BLADE_LIGHT) do
        local texture = "RVFElven" .. kind .. (look ~= "" and "_" .. look or "")
        whole = whole and read("textures/weapons/" .. texture .. ".png") ~= nil
        for n = 1, stars do
            local blade = B.bladeOf(weapon(kind .. look))
            local name = B.bladeModel(blade, n):match("^RVFBody%.(.+)$")
            whole = whole and read("models_X/weapons/" .. mesh .. "_" .. n .. ".x") ~= nil
                and scripts:find("model " .. name .. "\n    {\n        mesh = weapons/" .. mesh .. "_" .. n .. ",\n        texture = weapons/" .. texture .. ",", 1, true) ~= nil
        end
    end
    G.check(whole, kind .. ": a model, mesh and texture for each of its " .. stars .. " stars in all three looks")
end

local sword = B.bladeOf(weapon("Longsword"))
G.same(table.concat({ B.starsLit(sword, nil, 16), B.starsLit(sword, 16.1, 16), B.starsLit(sword, 16, 16), B.starsLit(sword, 10, 16),
    B.starsLit(sword, 4, 16), B.starsLit(sword, 0.5, 16) }, " "), "0 0 1 5 9 9", "dark beyond 16 tiles, one star at 16, half way at 10, all nine from 4")
G.check(not B.bladeWarns(weapon("Longsword", "common")) and B.bladeWarns(weapon("DaggerDark", "fine")) and B.bladeWarns(weapon("Glaive", "heirloom"))
    and not B.bladeWarns(weapon("Helm", "fine")) and not B.bladeWarns(nil), "only elven blades of Fine grade and up warn")

local ann = player("ann", 100.5, 100.5, true)
G.players = { ann }
ann.main = weapon("Longsword", "fine")
ann.off = ann.main
run(1000)
G.check(dark(ann.main) and #ann.heard == 0, "no zombies: dark, no glow, no sound")
G.check(built["RVFBody.RVFElvenLongsword_1"] and built["RVFBody.RVFElvenLongsword_9"] and not built["RVFBody.RVFElvenDagger_1"], "every stage is loaded before it is needed")

local z = zombie(110.5, 100.5)
run(400)
local early = lit(ann.main)
run(2000)
G.check(early > 0 and early < 5 and lit(ann.main) == 5, "ten tiles away: the light climbs star by star to the fifth")
G.same(table.concat(ann.heard, " "), "RVFBodyBladeWakes", "one hum as the blade wakes")
local blue, half = colours["RVFBody.ElvenLongsword"], ann.main.strength
G.check(blue and blue[3] > blue[1] and half > 0 and ann.main.tiles > 0, "the blade gives a blue light, as a lantern in the hand does")
local resets, changes = ann.resets, ann.main.changes
run(3000)
G.check(ann.resets == resets and ann.main.changes == changes, "nothing is rebuilt while nothing changes")

z.x = 110.9
run(1000)
G.same(lit(ann.main), 5, "a zombie swaying on the edge of a step does not make the star flicker")
z.x = 103
run(2000)
G.check(lit(ann.main) == 9 and ann.heard[2] == "RVFBodyBladeWarns" and #ann.heard == 2, "under four tiles: all stars, and the second hum")
G.check(ann.main.strength > half, "and the glow grows with the stars")

z.getTarget = function() return ann end
local seen = {}
for _ = 1, 60 do run(66) seen[lit(ann.main)] = true end
G.check(seen[9] and seen[8] and not seen[7], "hunted: the star nearest the tip blinks")

z.dead = true
run(3000)
G.check(dark(ann.main), "the zombie is dead: the light runs back and the glow is gone")
z.dead = false
run(2000)
G.same(#ann.heard, 2, "no new hum within twenty seconds")

local held = ann.main
ann.main, ann.off = nil, nil
G.fire("OnEquipPrimary", ann, nil)
G.check(dark(held), "sheathed: dark at once, so it is saved and dropped dark")
ann.main = held
run(2000)
ann.vehicle = {}
run(1000)
G.check(dark(held), "no light in a vehicle")
ann.vehicle = nil
run(2000)
G.fire("OnPlayerDeath", ann)
G.check(dark(held), "the light dies with its bearer")

held.sprite = "RVFBody.RVFElvenLongsword_7"
G.fire("OnCreatePlayer", 0, ann)
G.same(lit(held), 0, "a blade saved while lit starts dark")

SandboxVars.RVFBody.BladeHum = false
local bob, far = player("bob", 104, 104, false), player("far", 300, 300, false)
bob.main, far.main = weapon("DaggerDark", "masterwork"), weapon("GlaiveWood", "fine")
G.players = { ann, bob, far }
getNumActivePlayers = function() return 1 end
G.client = true
ann.heard = {}
run(3000)
G.check(lit(bob.main) == 5 and dark(far.main), "a friend's dagger lights up on my screen too, one far away does not")
G.check(#ann.heard == 0 and #bob.heard == 0, "no hum with the option off, never one from a friend's blade")
SandboxVars.RVFBody.BladeLight = false
run(1000)
G.check(dark(held) and dark(bob.main), "the sandbox option puts every blade out")
SandboxVars.RVFBody.BladeLight, SandboxVars.RVFBody.BladeRange = true, 6
run(1000)
z.x = 110
run(3000)
G.same(lit(held), 0, "a shorter warning distance keeps it dark at nine tiles")
RVFBody_lightColour = nil
SandboxVars.RVFBody.BladeRange, held.strength = 16, 0
run(3000)
G.check(lit(held) > 0 and held.strength == 0, "without the Java part the stars still fill, with no glow of the wrong colour")
G.finish()
