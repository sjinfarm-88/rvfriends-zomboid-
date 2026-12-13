---@diagnostic disable: undefined-global
-- RVFriendsCareers: shared start helper for our careers (Semi Truck Driver, Nomad, Professor).
-- Checked against Project Zomboid 42.22.2 (decompiled game + vanilla Lua), 2026-12-13.
--
-- START SPOT. The creation screen picks spawnRegion.points[profession:getName()] and falls back to
-- points.unemployed (client/OptionScreens/CharacterCreationProfession.lua:1092,
-- CoopCharacterCreation.lua:18). getName() is the registry PATH without the namespace, so
-- "rvfriendscareers:rvf_semidriver" reads points.rvf_semidriver. SpawnRegionMgr.getSpawnRegions
-- (shared/SpawnRegions.lua) fires OnSpawnRegionsLoaded with the regions on the machine that loads
-- them: single player, or the server (clients get the server's tables). So we fill points[key] there.
-- Each of the region's own home points is mapped to the career's site nearest to it, so a random
-- start in a big region ("Anywhere") still leads to the site nearest where the player would have been.
--
-- KIT AND VEHICLE. OnNewGame(player, square) fires once for a new character on the machine that builds
-- it (single player, or the server in CreatePlayerPacket) before it is saved and sent; never on a
-- client. Items added there ride that snapshot. The vehicle cannot be placed then (in single player the
-- world round the start is not loaded yet), so it is filed in world mod data and parked from
-- EveryOneMinute once the start square exists (HydeCo Job Fair's tested pattern).
-- addVehicleDebug returns the vehicle even when the engine refused the spot; only a vehicle with a
-- square was placed. A trailer is hitched with addPointConstraint, the call vanilla's own
-- attachTrailer command makes on the server (server/Vehicles/VehicleCommands.lua).

RVFCareers = RVFCareers or {}
local R = RVFCareers
R.starts = R.starts or {}     -- key -> { sites = { {x,y,z,name}, ... } }
R.kits = R.kits or {}         -- key -> function(player)
R.vehicles = R.vehicles or {} -- key -> spec (see registerVehicle)
R.TRIES = 15                  -- game minutes to keep trying to park
R.RADIUS = 45                 -- squares searched round the start for a clear strip
R.PENDING = "RVFriendsCareers_pending"

local function log(s) print("[RVFriendsCareers] " .. tostring(s)) end
R.log = log

-- ========================================================== registration
-- sites: list of { x, y, z, name }. A site's square is where the player stands at the start.
function R.registerStart(key, sites)
    R.starts[key] = { sites = sites }
end

function R.registerKit(key, fn)
    R.kits[key] = fn
end

-- spec = {
--   script = "Base.SemiTruck",           vehicle script
--   trailer = "Base.SemiTrailerContainer", optional trailer script
--   hitch = { "trailerTruck", "trailerTruck" }, attachment on the vehicle, attachment on the trailer
--   length = 24, width = 4,               clear strip (squares) needed for the whole rig
--   fill = function(vehicle, trailer, player), optional, after parking
--   message = "Your rig is parked nearby.",
-- }
function R.registerVehicle(key, spec)
    R.vehicles[key] = spec
end

-- ========================================================== helpers
function R.professionKey(player)
    local ok, key = pcall(function()
        local desc = player:getDescriptor()
        local prof = desc and desc:getCharacterProfession()
        return prof and prof:getName() or nil
    end)
    if ok then return key end
    return nil
end

local function authority()
    if isClient and isClient() then return false end
    return true
end
R.authority = authority

local function playerKey(player)
    if isServer and isServer() then
        local ok, name = pcall(function() return player:getUsername() end)
        if ok and name then return "u:" .. tostring(name) end
    end
    local ok, n = pcall(function() return player:getPlayerNum() end)
    return "p:" .. tostring(ok and n or 0)
end
R.playerKey = playerKey

local function players()
    local out = {}
    if isServer and isServer() then
        local list = getOnlinePlayers and getOnlinePlayers() or nil
        if list then
            for i = 0, list:size() - 1 do out[#out + 1] = list:get(i) end
        end
    else
        local n = getNumActivePlayers and getNumActivePlayers() or 1
        for i = 0, n - 1 do
            local p = getSpecificPlayer(i)
            if p then out[#out + 1] = p end
        end
    end
    return out
end
R.players = players

local function pending()
    if not (ModData and ModData.getOrCreate) then return nil end
    return ModData.getOrCreate(R.PENDING)
end

local function give(player, item)
    if not item then return end
    local inv = player:getInventory()
    pcall(function() inv:AddItem(item) end)
    if isServer and isServer() and sendAddItemToContainer then
        pcall(function() sendAddItemToContainer(inv, item) end)
    end
end
R.give = give

local function add(container, fullType, n)
    local out = {}
    for _ = 1, n or 1 do
        local ok, item = pcall(function() return container:AddItem(fullType) end)
        if ok and item then out[#out + 1] = item end
    end
    return out
end
R.add = add

-- ========================================================== start spots
local function nearestSite(sites, x, y)
    local best, bd = nil, nil
    for _, s in ipairs(sites) do
        local dx, dy = s[1] - x, s[2] - y
        local d = dx * dx + dy * dy
        if not bd or d < bd then best, bd = s, d end
    end
    return best
end

local function fillRegion(region)
    if type(region) ~= "table" or type(region.points) ~= "table" then return 0 end
    local home = region.points.unemployed
    if type(home) ~= "table" or #home == 0 then return 0 end
    local n = 0
    for key, start in pairs(R.starts) do
        local list, listed = {}, {}
        for _, h in ipairs(home) do
            if type(h) == "table" and h.posX and h.posY and not h.worldX then
                local s = nearestSite(start.sites, h.posX, h.posY)
                if s and not listed[s] then
                    listed[s] = true
                    list[#list + 1] = { posX = s[1], posY = s[2], posZ = s[3] or 0 }
                end
            end
        end
        if #list > 0 then
            -- SquareGrail's note: the server never picks the last entry, so repeat the first at the end
            local f = list[1]
            list[#list + 1] = { posX = f.posX, posY = f.posY, posZ = f.posZ }
            region.points[key] = list
            n = n + 1
        end
    end
    return n
end

function R.onSpawnRegionsLoaded(regions)
    if type(regions) ~= "table" then return end
    local total = 0
    for _, region in ipairs(regions) do
        local ok, n = pcall(fillRegion, region)
        if ok and n then total = total + n else log("region failed: " .. tostring(n)) end
    end
    log("career start lists set: " .. tostring(total))
end

-- ========================================================== new character
function R.onNewGame(player, square)
    if not authority() or not player then return end
    local key = R.professionKey(player)
    if not key then return end
    local p = pending()
    local pk = playerKey(player)
    if p then p[pk] = nil end                         -- a new character starts with nothing pending
    local kit = R.kits[key]
    if kit then
        local ok, err = pcall(kit, player)
        log(key .. ": kit " .. (ok and "given" or ("failed: " .. tostring(err))))
    end
    if R.vehicles[key] and p then
        p[pk] = { key = key, x = math.floor(player:getX()), y = math.floor(player:getY()), tries = R.TRIES }
        log(key .. ": vehicle to park near " .. p[pk].x .. "," .. p[pk].y)
    end
end

-- ========================================================== parking
-- ground a vehicle body may stand on: a floor and nothing solid, no stairs, no room, outside, no car
local function openGround(sq)
    if not sq then return false end
    local ok, good = pcall(function()
        return sq:isFree(false) and not sq:HasStairs() and sq:getRoom() == nil and sq:isOutside()
            and sq:getVehicleContainer() == nil
    end)
    return ok and good == true
end

local function edgeBlocked(a, b)
    if not (a and b) then return true end
    local ok, blocked = pcall(function()
        return a:isBlockedTo(b) or a:isSomethingTo(b) or a:isHoppableTo(b)
    end)
    return not ok or blocked == true
end

-- A strip starts at (x, y), runs len squares toward +y (alongY) or +x, and is wide squares across.
-- Second result when no strip fits: true when a square that was asked for is not loaded.
local function findStrip(cx, cy, z, len, wide)
    local cell = getCell and getCell() or nil
    if not cell then return nil, true end
    local squares, open, northBlocked, westBlocked, unloaded = {}, {}, {}, {}, false
    local function square(x, y)
        local k = x * 100000 + y
        if squares[k] == nil then
            squares[k] = cell:getGridSquare(x, y, z) or false
            unloaded = unloaded or not squares[k]
        end
        return squares[k] or nil
    end
    local function isOpen(x, y)
        local k = x * 100000 + y
        if open[k] == nil then open[k] = openGround(square(x, y)) end
        return open[k]
    end
    local function blocked(asked, x, y, px, py)
        local k = x * 100000 + y
        if asked[k] == nil then asked[k] = edgeBlocked(square(px, py), square(x, y)) end
        return asked[k]
    end
    local w0 = -math.floor(wide / 2)
    local function stripFits(x, y, alongY)
        for i = 0, len - 1 do
            for j = w0, w0 + wide - 1 do
                local xx, yy = x + j, y + i
                if not alongY then xx, yy = x + i, y + j end
                if not isOpen(xx, yy) then return false end
                local north, west = i > 0, j > w0
                if not alongY then north, west = west, north end
                if north and blocked(northBlocked, xx, yy, xx, yy - 1) then return false end
                if west and blocked(westBlocked, xx, yy, xx - 1, yy) then return false end
            end
        end
        return true
    end
    for r = 2, R.RADIUS do
        for d = -r, r do
            for side = 1, 4 do
                local x, y = cx + d, cy + d
                if side == 1 then y = cy - r elseif side == 2 then y = cy + r
                elseif side == 3 then x = cx - r else x = cx + r end
                local first = ZombRand(2) == 0
                for k = 0, 1 do
                    local alongY = (k == 0) == first
                    if stripFits(x, y, alongY) then return { x = x, y = y, alongY = alongY } end
                end
            end
        end
    end
    return nil, unloaded
end
R.findStrip = findStrip

local function placed(v)
    if not v then return false end
    local ok, sq = pcall(function() return v:getSquare() end)
    return ok and sq ~= nil
end

local function attachOffsetZ(scriptName, attachment)
    local ok, z = pcall(function()
        local s = getScriptManager():getVehicle(scriptName)
        local a = s:getAttachmentById(attachment)
        local oz = a:getOffset():z()
        local m = s:getModel()
        if m and m:getOffset() then oz = oz + m:getOffset():z() end
        return oz
    end)
    if ok then return z end
    return nil
end

local function fillTanks(v)
    if not v then return end
    pcall(function()
        for i = 0, v:getPartCount() - 1 do
            local part = v:getPartByIndex(i)
            if part:isContainer() and part:getItemContainer() == nil and part:getContainerCapacity() > 0 then
                local id = part:getId()
                if id and string.find(id, "GasTank") then
                    part:setContainerContentAmount(part:getContainerCapacity())
                    v:transmitPartModData(part)
                end
            end
            local item = part:getInventoryItem()
            if item and part:getId() == "Battery" and item.setCurrentUses and item.getMaxUses then
                item:setCurrentUses(item:getMaxUses())
                v:transmitPartItem(part)
            end
        end
    end)
end
R.fillTanks = fillTanks

-- Lays the vehicle at the front of the strip facing out of it, the trailer behind, then hitches.
function R.parkRig(player, spec, cx, cy)
    local len = spec.length or 6
    local wide = spec.width or 3
    local strip, unloaded = findStrip(cx, cy, 0, len, wide)
    if not strip then return false, not unloaded end
    local cell = getCell()
    -- vehicle body length along the strip, from its script extents (z) when readable
    local truckLen = 10
    pcall(function() truckLen = math.ceil(getScriptManager():getVehicle(spec.script):getExtents():z()) end)
    local dir = strip.alongY and IsoDirections.N or IsoDirections.W
    local half = math.floor(truckLen / 2) + 1
    -- the truck goes at one end of the strip facing out of it, so the trailer lies along the strip.
    -- Which way a direction faces is read back from the placed truck, not assumed.
    for _, atLow in ipairs({ true, false }) do
        local t = atLow and half or (len - 1 - half)
        local tx, ty = strip.x, strip.y + t
        if not strip.alongY then tx, ty = strip.x + t, strip.y end
        local ok, truck = pcall(function() return addVehicleDebug(spec.script, dir, nil, cell:getGridSquare(tx, ty, 0)) end)
        if ok and placed(truck) then
            local fwd = nil
            pcall(function()
                local f = truck:getForwardVector(Vector3f.new())
                fwd = { f:x(), f:z() }
            end)
            if not fwd then return R.finishRig(player, spec, truck, nil) end
            local along = strip.alongY and fwd[2] or fwd[1]   -- + means facing toward the strip's high end
            local facesOut = (atLow and along < 0) or ((not atLow) and along > 0)
            if facesOut or not atLow then
                return R.finishRig(player, spec, truck, fwd)
            end
            pcall(function() truck:permanentlyRemove() end)   -- faced into the strip: put it at the other end
        end
    end
    return false
end

function R.finishRig(player, spec, truck, fwd)
    fillTanks(truck)
    local key = nil
    pcall(function() key = truck:createVehicleKey() end)
    give(player, key)
    local trailer = nil
    if spec.trailer and fwd then
        local hz = attachOffsetZ(spec.script, spec.hitch[1])
        local tz = attachOffsetZ(spec.trailer, spec.hitch[2])
        if hz and tz then
            local hx, hy = truck:getX() + fwd[1] * hz, truck:getY() + fwd[2] * hz
            local cxT, cyT = hx - fwd[1] * tz, hy - fwd[2] * tz
            local dir = truck:getDir()
            local ok, t = pcall(function()
                return addVehicleDebug(spec.trailer, dir, nil, getCell():getGridSquare(math.floor(cxT + 0.5), math.floor(cyT + 0.5), 0))
            end)
            if ok and placed(t) then
                trailer = t
                local okA, err = pcall(function() truck:addPointConstraint(nil, trailer, spec.hitch[1], spec.hitch[2]) end)
                if okA and truck:getVehicleTowing() == trailer then
                    log("trailer " .. spec.trailer .. " hitched")
                else
                    log("trailer " .. spec.trailer .. " placed, hitch failed: " .. tostring(okA and "the truck does not tow it" or err))
                end
            else
                log("trailer " .. spec.trailer .. " could not be placed behind the truck")
            end
        else
            local missing = hz and (spec.hitch[2] .. " of " .. spec.trailer) or (spec.hitch[1] .. " of " .. spec.script)
            log("trailer " .. spec.trailer .. " left out: attachment " .. missing .. " could not be read")
        end
    end
    if spec.fill then
        local okF, errF = pcall(spec.fill, truck, trailer, player)
        if not okF then log(spec.script .. ": fill failed: " .. tostring(errF)) end
    end
    log(playerKey(player) .. ": " .. spec.script .. " parked at " .. math.floor(truck:getX()) .. "," .. math.floor(truck:getY()))
    if spec.message then
        pcall(function() HaloTextHelper.addGoodText(player, spec.message) end)
    end
    return true
end

function R.everyMinute()
    if not authority() then return end
    local p = pending()
    if not p then return end
    for _, player in ipairs(players()) do
        local pk = playerKey(player)
        local job = p[pk]
        if job then
            local spec = R.vehicles[job.key]
            local here = getCell() and getCell():getGridSquare(job.x, job.y, 0)
            if spec and here then
                local ok, done, noSpace = pcall(R.parkRig, player, spec, job.x, job.y)
                if not ok then log("parking failed: " .. tostring(done)) end
                job.tries = (job.tries or 0) - 1
                if (ok and done) or noSpace or job.tries <= 0 then
                    if not (ok and done) then log(pk .. ": no clear space for the " .. tostring(spec.script)) end
                    p[pk] = nil
                end
            elseif not spec then
                p[pk] = nil
            end
        end
    end
end

if Events then
    if Events.OnSpawnRegionsLoaded then Events.OnSpawnRegionsLoaded.Add(R.onSpawnRegionsLoaded) end
    if Events.OnNewGame then Events.OnNewGame.Add(R.onNewGame) end
    if Events.EveryOneMinute then Events.EveryOneMinute.Add(R.everyMinute) end
end

return R
