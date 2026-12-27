local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded, handlers = {}, {}
function require(name)
    if not name:find("^RVFGuns/") then return true end
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end
Events = setmetatable({}, { __index = function(_, event)
    return { Add = function(handler) handlers[event] = handler end }
end })
function instanceof(object, class) return object ~= nil and object.class == class end
local onServer, onClient, now, sent, flying = false, false, 100, {}, {}
function isServer() return onServer end
function isClient() return onClient end
function getTimestamp() return now end
function sendClientCommand(_, _, command, args) table.insert(sent, { command = command, args = args }) end
function instanceItem(fullType) return { getFullType = function() return fullType end } end
IsoMolotovCocktail = { new = function(_, x, y, _, speedX, speedY, shell, player)
    local shot = { x = x + speedX * 2.7, y = y + speedY * 2.7, shell = shell, player = player }
    table.insert(flying, shot)
    return shot
end }

local lastId = 0
local function newGun(fullType, rounds)
    lastId = lastId + 1
    local id = lastId
    local gun = { class = "HandWeapon", rounds = rounds or 1 }
    function gun:getFullType() return fullType end
    function gun:getID() return id end
    function gun:getCurrentAmmoCount() return self.rounds end
    return gun
end
ISReloadWeaponAction = { loadAmmo = function(self) self.gun.rounds = 1 end }
local function newSquare(x, y) return { getX = function() return x end, getY = function() return y end } end
local here = newSquare(100, 100)
local player = { target = newSquare(120, 100), gun = newGun("RVFGuns.M79") }
function player:getX() return 100.5 end
function player:getY() return 100.5 end
function player:getZ() return 0 end
function player:getCell() return {} end
function player:isLocalPlayer() return true end
function player:getOnlineID() return 3 end
function player:getCurrentSquare() return here end
function player:getAttackTargetSquare() return self.target end
function player:getPrimaryHandItem() return self.gun end
function player:getForwardDirection() return { getX = function() return 0 end, getY = function() return 1 end } end
function player:DistToSquared(x, y) return (x - 100.5) ^ 2 + (y - 100.5) ^ 2 end

dofile(LUA .. "client/RVFGuns_Launcher.lua")
local function near(a, b) return math.abs(a - b) < 1e-6 end
local function fire()
    flying, sent = {}, {}
    handlers.OnWeaponSwingHitPoint(player, player.gun)
    return flying[1]
end

local shot = fire()
check("the grenade flies to the square aimed at", near(shot.x, 120.5) and near(shot.y, 100.5))
check("alone, no server is asked", #sent == 0)
player.target = newSquare(200, 100)
check("it comes no further than its range", near(fire().x, 140.5))
player.target = nil
check("without a square it flies straight ahead", near(fire().y, 140.5))
player.gun = newGun("Base.Pistol")
check("other guns throw nothing", fire() == nil)
player.gun, player.target, onClient = newGun("RVFGuns.M79"), newSquare(120, 100), true
fire()
check("a player on a server asks it for the shot", #sent == 1 and sent[1].command == "launch" and near(sent[1].args.x, 20))

onServer = true
dofile(LUA .. "server/RVFGuns_Launcher.lua")
local serverSawShot = handlers.OnWeaponSwingHitPoint
local function launch(args)
    flying = {}
    handlers.OnClientCommand("RVFGuns", "launch", player, args)
    return flying[1]
end
check("the server's grenade lands there too", near(launch({ x = 20, y = 0 }).x, 120.5))
check("one round gives one grenade", launch({ x = 20, y = 0 }) == nil)
player.gun.rounds = 0
serverSawShot(player, player.gun)
now = now + 60
check("an empty launcher gives none, however long one waits", launch({ x = 20, y = 0 }) == nil)
ISReloadWeaponAction.loadAmmo({ gun = player.gun })
check("a new round gives the next one, and the server keeps to the range", near(launch({ x = 500, y = 0 }).x, 140.5))
player.gun = newGun("RVFGuns.M72")
player.gun.rounds = 0
serverSawShot(player, player.gun)
check("a shot whose news arrives before its aim still flies", near(launch({ x = 20, y = 0 }).x, 120.5))
check("but once only", launch({ x = 20, y = 0 }) == nil)
player.gun = newGun("RVFGuns.M79")
check("nonsense for an aim throws nothing", launch({ x = 0 / 0, y = 0 }) == nil and launch({ x = "far", y = {} }) == nil and launch(nil) == nil)
player.gun = newGun("Base.Pistol")
check("the server wants a launcher in the hands", launch({ x = 20, y = 0 }) == nil)

local function land(fullType, distance)
    local trap = { range = 4 }
    function trap:getHandWeapon() return instanceItem(fullType) end
    function trap:getAttacker() return player end
    function trap:setExplosionRange(range) self.range = range end
    function trap:setExplosionPower() end
    function trap:setExplosionSound(sound) self.silent = sound == nil end
    handlers.OnThrowableExplode(trap, newSquare(100 + distance, 100))
    return trap
end
check("too near, it doesn't go off", land("RVFGuns.Shell_40mm_HE", 14).range == 0 and land("RVFGuns.Shell_40mm_HE", 14).silent)
check("from 15 tiles it does", land("RVFGuns.Shell_40mm_HE", 15).range == 4)
check("a LAW's rocket is armed after 10 tiles", land("RVFGuns.Rocket_66mm", 9).range == 0 and land("RVFGuns.Rocket_66mm", 10).range == 4)
check("a pipe bomb goes off anywhere", land("Base.PipeBomb", 2).range == 4)

print(failed == 0 and "RVF Guns launcher: all passed" or ("RVF Guns launcher: " .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
