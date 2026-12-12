-- RVFriends Reload Trace: logging only, no gameplay change.
-- Every wrapper calls the original with the same arguments and returns its results; logging runs in pcall.
require "TimedActions/ISReloadWeaponAction"
require "TimedActions/ISRackFirearm"
require "TimedActions/ISUnloadBulletsFromFirearm"

local TAG = "[RVFReloadTrace]"
local SIDE = isServer() and "SERVER" or (isClient() and "CLIENT" or "SP")

local function gunState(gun)
    if not gun or not instanceof(gun, "HandWeapon") or not gun:isRanged() then return "nogun" end
    local md = gun:getModData()
    return string.format("%s id=%s ammo=%d/%d chambered=%s spentCh=%s spentCount=%d jam=%s boltOpen=%s",
        tostring(gun:getFullType()), tostring(gun:getID()), gun:getCurrentAmmoCount(), gun:getMaxAmmo(),
        tostring(gun:isRoundChambered()), tostring(gun:isSpentRoundChambered()), gun:getSpentRoundCount(),
        tostring(gun:isJammed()), tostring(md and md.gunworksBoltOpen))
end

local function who(chr)
    if not chr then return "?" end
    local ok, n = pcall(function() return chr:getUsername() end)
    return ok and tostring(n) or "?"
end

local function log(msg)
    print(TAG .. " " .. SIDE .. " t=" .. tostring(getTimestampMs()) .. " " .. msg)
end

local function actionInfo(self)
    local s = tostring(self):gsub("table: ", "")
    local extra = ""
    if self.gunworksReloadStep then extra = extra .. " step=" .. tostring(self.gunworksReloadStep) end
    if self.gunworksRackPhase then extra = extra .. " phase=" .. tostring(self.gunworksRackPhase) end
    if self.ammoCount then extra = extra .. " wantRounds=" .. tostring(self.ammoCount) end
    return "act=" .. s .. extra
end

local function wrap(cls, clsName, method)
    local orig = cls[method]
    if type(orig) ~= "function" then return end
    cls[method] = function(self, ...)
        local before = ""
        pcall(function() before = gunState(self and self.gun) end)
        local argv, argn = { ... }, select("#", ...)
        local res = { orig(self, ...) }
        pcall(function()
            local args = ""
            for i = 1, argn do args = args .. " " .. tostring(argv[i]) end
            log(string.format("%s:%s(%s) %s by=%s | before: %s | after: %s", clsName, method, args,
                actionInfo(self), who(self.character), before, gunState(self.gun)))
        end)
        return unpack(res)
    end
end

local installed = false
local function install()
    if installed then return end
    installed = true
    for _, m in ipairs({ "start", "serverStart", "animEvent", "loadAmmo", "ejectSpentRounds", "perform", "stop", "complete", "forceComplete" }) do
        wrap(ISReloadWeaponAction, "Reload", m)
    end
    for _, m in ipairs({ "start", "serverStart", "animEvent", "rackBullet", "removeBullet", "ejectSpentRounds",
                         "chamberRound", "removeRoundFromChamber", "removeRoundFromTube", "perform", "stop", "complete", "forceComplete" }) do
        wrap(ISRackFirearm, "Rack", m)
    end
    for _, m in ipairs({ "start", "serverStart", "animEvent", "perform", "stop", "complete" }) do
        wrap(ISUnloadBulletsFromFirearm, "Unload", m)
    end

    -- The shot: same Remove / Add convention every gun mod uses, so ours is the outermost link.
    local onShoot = ISReloadWeaponAction.onShoot
    if type(onShoot) == "function" then
        Events.OnWeaponSwingHitPoint.Remove(onShoot)
        ISReloadWeaponAction.onShoot = function(player, weapon, ...)
            local before = ""
            pcall(function() before = gunState(weapon) end)
            local res = { onShoot(player, weapon, ...) }
            pcall(function() log("onShoot by=" .. who(player) .. " | before: " .. before .. " | after: " .. gunState(weapon)) end)
            return unpack(res)
        end
        Events.OnWeaponSwingHitPoint.Add(ISReloadWeaponAction.onShoot)
    end
    log("installed (wrappers on reload, rack, unload, onShoot)")
end

-- Late, after Hot Brass (OnInitGlobalModData) and every file-load hook.
Events.OnInitGlobalModData.Add(install)
if Events.OnGameStart then Events.OnGameStart.Add(install) end

-- Every trigger pull, with the gun state at that moment (a dry pull never reaches onShoot).
Events.OnWeaponSwing.Add(function(chr, weapon)
    pcall(function()
        if weapon and instanceof(weapon, "HandWeapon") and weapon:isRanged() then
            log("triggerPull by=" .. who(chr) .. " canShoot=" .. tostring(ISReloadWeaponAction.canShoot(chr, weapon))
                .. " | " .. gunState(weapon))
        end
    end)
end)

-- Any change in the held gun's rounds, whoever caused it (server weapon syncs included).
local last = {}
local function watch(chr)
    local gun = chr:getPrimaryHandItem()
    local key = who(chr)
    local s = gunState(gun)
    if last[key] ~= s then
        local q = ""
        pcall(function()
            local queue = ISTimedActionQueue.getTimedActionQueue(chr)
            local cur = queue and queue.queue and queue.queue[1]
            q = cur and (" running=" .. tostring(cur.Type)) or " running=none"
        end)
        log("state by=" .. key .. q .. " | " .. s)
        last[key] = s
    end
end

if isServer() then
    Events.OnTick.Add(function()
        pcall(function()
            local players = getOnlinePlayers()
            for i = 0, players:size() - 1 do watch(players:get(i)) end
        end)
    end)
else
    Events.OnPlayerUpdate.Add(function(chr)
        pcall(function() if chr:isLocalPlayer() then watch(chr) end end)
    end)
end
