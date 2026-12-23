local Catalog = require("RVFGuns/Catalog")
local Gun = require("RVFGuns/Gun")

local Launcher = {}

Launcher.RANGE = 40

local MUZZLE_HEIGHT = 0.3
-- The game slows a thrown thing down so that it comes this many times its starting speed.
local WAY_PER_SPEED = 2.7

local ARMS_AFTER = 15
local armsAfter = {}
for _, gun in pairs(Catalog.guns) do
    if gun.throws then armsAfter[gun.throws] = gun.armsAfter or ARMS_AFTER end
end

function Launcher.way(player)
    local square = player:getAttackTargetSquare()
    if square and square ~= player:getCurrentSquare() then
        return Launcher.within(square:getX() + 0.5 - player:getX(), square:getY() + 0.5 - player:getY())
    end
    local ahead = player:getForwardDirection()
    return ahead:getX() * Launcher.RANGE, ahead:getY() * Launcher.RANGE
end

function Launcher.within(x, y)
    local length = math.sqrt(x * x + y * y)
    if length <= Launcher.RANGE then return x, y end
    return x * Launcher.RANGE / length, y * Launcher.RANGE / length
end

function Launcher.shoot(player, gun, x, y)
    local shell = instanceItem(Gun.info(gun).throws)
    return IsoMolotovCocktail.new(player:getCell(), player:getX(), player:getY(), player:getZ() + MUZZLE_HEIGHT,
        x / WAY_PER_SPEED, y / WAY_PER_SPEED, shell, player)
end

-- A grenade or rocket arms itself on the way and only thuds when it lands too near.
local function disarmWhenNear(trap, square)
    local shell, player = trap:getHandWeapon(), trap:getAttacker()
    local distance = shell and player and armsAfter[shell:getFullType()]
    if not distance or player:DistToSquared(square:getX() + 0.5, square:getY() + 0.5) >= distance ^ 2 then return end
    trap:setExplosionRange(0)
    trap:setExplosionPower(0)
    trap:setExplosionSound(nil)
end

Events.OnThrowableExplode.Add(disarmWhenNear)

return Launcher
