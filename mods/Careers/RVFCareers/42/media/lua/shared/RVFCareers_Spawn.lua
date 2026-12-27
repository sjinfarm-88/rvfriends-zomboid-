RVFCareers = RVFCareers or {}
local R = RVFCareers
R.starts = R.starts or {}
R.kits = R.kits or {}
R.vehicles = R.vehicles or {}
R.wanted = R.wanted or {}
R.fills = R.fills or {}
R.TRIES = 15
R.RADIUS = 45
R.PENDING = "RVFriendsCareers_pending"
R.GIVEN = "RVFCareers_rigsGiven"
R.PLAYER_ROOM = 2

local function log(s) print("[RVFCareers] " .. tostring(s)) end
R.log = log

-- sites: { { x, y, z, name }, ... }; the player stands on a site's square at the start
function R.registerStart(key, sites)
    R.starts[key] = { sites = sites }
end

function R.registerKit(key, fn)
    R.kits[key] = fn
end

-- A career with several of them gives each character one. docs/MAINTAINING.md names what a spec holds
function R.registerVehicle(key, spec)
    R.vehicles[key] = R.vehicles[key] or {}
    table.insert(R.vehicles[key], spec)
end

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

local function nearestSite(sites, x, y)
    local best, bd = nil, nil
    for _, s in ipairs(sites) do
        local dx, dy = s[1] - x, s[2] - y
        local d = dx * dx + dy * dy
        if not bd or d < bd then best, bd = s, d end
    end
    return best
end

-- The creation screen and the server read points[profession:getName()]: the id without its namespace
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
            -- The server picks with Rand.Next(1, #list), which never returns the last entry: the first is there again
            local f = list[1]
            list[#list + 1] = { posX = f.posX, posY = f.posY, posZ = f.posZ }
            region.points[key] = list
            n = n + 1
        end
    end
    return n
end

-- Fires only where the regions are loaded: single player or the server. Clients get the server's tables
function R.onSpawnRegionsLoaded(regions)
    if type(regions) ~= "table" then return end
    local total = 0
    for _, region in ipairs(regions) do
        local ok, n = pcall(fillRegion, region)
        if ok and n then total = total + n else log("region failed: " .. tostring(n)) end
    end
    log("career start lists set: " .. tostring(total))
end

local function scriptExists(name)
    local ok, script = pcall(function() return getScriptManager():getVehicle(name) end)
    return ok and script ~= nil
end

local function scriptsHere(key, standIns)
    local here = {}
    for _, spec in ipairs(R.vehicles[key] or {}) do
        if (spec.fallback == true) == standIns and scriptExists(spec.script) then here[#here + 1] = spec.script end
    end
    return here
end

-- The order to try a career's vehicles in: the one the world's settings ask for (R.wanted[key]), then those given least
-- often in this world, at random among equals. The stand-ins count only in a game that has none of the others
function R.rigOrder(key)
    local wanted = R.wanted[key] and R.wanted[key]() or nil
    local given = ModData.getOrCreate(R.GIVEN)
    local left, order = scriptsHere(key, false), {}
    if #left == 0 then left = scriptsHere(key, true) end
    while #left > 0 do
        local least, best = nil, {}
        for i, script in ipairs(left) do
            local times = script == wanted and -1 or given[script] or 0
            if not least or times < least then least, best = times, {} end
            if times == least then best[#best + 1] = i end
        end
        order[#order + 1] = table.remove(left, best[ZombRand(#best) + 1])
    end
    return order
end

local function specOf(key, script)
    for _, spec in ipairs(R.vehicles[key] or {}) do
        if spec.script == script then return spec end
    end
    return nil
end

-- Fires in single player, on the server (before the character is saved and sent; square is nil) and on
-- an MP client. Only the non-client acts; what it adds here goes out with the character
function R.onNewGame(player, square)
    if not authority() or not player then return end
    local key = R.professionKey(player)
    if not key then return end
    local p = pending()
    local pk = playerKey(player)
    if p then p[pk] = nil end
    local kit = R.kits[key]
    if kit then
        local ok, err = pcall(kit, player)
        log(key .. ": kit " .. (ok and "given" or ("failed: " .. tostring(err))))
    end
    -- The start square may not be loaded yet: the vehicle is filed in world mod data and parked from EveryOneMinute
    if R.vehicles[key] and p then
        p[pk] = { key = key, x = math.floor(player:getX()), y = math.floor(player:getY()), tries = R.TRIES }
        log(key .. ": vehicle to park near " .. p[pk].x .. "," .. p[pk].y)
    end
end

local function openGround(sq)
    if not sq then return false end
    -- isFree(false) is false on open water too: each water floor tile of 42.22.2 carries solidtrans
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

-- A strip starts at (x, y), runs len squares toward +y (alongY) or +x, and is wide squares across
local function findStrip(cx, cy, z, len, wide)
    local cell = getCell and getCell() or nil
    if not cell then return nil, true end
    local squares, open, northBlocked, westBlocked, unloaded = {}, {}, {}, {}, false
    local standing = players()
    local function onSomeone(x, y)
        for _, p in ipairs(standing) do
            if math.abs(p:getX() - x - 0.5) <= R.PLAYER_ROOM and math.abs(p:getY() - y - 0.5) <= R.PLAYER_ROOM then return true end
        end
        return false
    end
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
        if open[k] == nil then open[k] = openGround(square(x, y)) and not onSomeone(x, y) end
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

-- addVehicleDebug returns a vehicle even when the engine refused the spot: only one with a square exists
local function placed(v)
    if not v then return false end
    local ok, sq = pcall(function() return v:getSquare() end)
    return ok and sq ~= nil
end

-- Script offsets come already multiplied by the model scale; an attachment sits at model offset + its own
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

-- A repair fits everything a vehicle can carry, so the extras the game made it without come off again.
-- The engines Maskarad's Summer Car looks after must not get the game's own repair
function R.repair(v, spec)
    local without = {}
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        for _, pattern in ipairs(spec.extras or {}) do
            if string.find(part:getId(), pattern) and not part:getInventoryItem() then without[part:getId()] = true end
        end
    end
    local summerCar = MSC and MSC.EngineDebugRepair and MSC.EngineDebugRepair.repairVehicle
    local engineDone = summerCar and v:getPartById("Engine") and summerCar(v)
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        if not without[part:getId()] then
            if not (engineDone and part:getId() == "Engine") then part:repair() end
        elseif part:getInventoryItem() then
            part:setInventoryItem(nil)
            v:transmitPartItem(part)
            local init = part:getLuaFunction("init")
            if init then VehicleUtils.callLua(init, v, part) end
        end
    end
    v:setRust(0)
    v:transmitRust()
    for _, side in ipairs({ "Front", "Rear", "Left", "Right" }) do v:setBloodIntensity(side, 0) end
    v:transmitBlood()
end

-- The first of these item types the game has. A string stands for itself
function R.itemHere(types)
    for _, fullType in ipairs(type(types) == "table" and types or { types }) do
        if getScriptManager():FindItem(fullType) then return fullType end
    end
    return nil
end

-- Puts an item into the first of these parts' containers that has room for it, the last one if none has. The game empties
-- a new vehicle's containers for its loot unless they count as searched.
function R.stow(v, partIds, fullType)
    local container, item = nil, nil
    for _, id in ipairs(partIds) do
        local part = v:getPartById(id)
        local c = part and part:getItemContainer()
        if c then
            if item then container:Remove(item) end
            c:setExplored(true)
            container, item = c, c:AddItem(fullType)
            if not item or c:getContentsWeight() <= c:getCapacity() then break end
        end
    end
    if item and isServer and isServer() and sendAddItemToContainer then sendAddItemToContainer(container, item) end
    return item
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

function R.parkRig(player, spec, cx, cy, fill)
    local len = spec.length or 6
    local wide = spec.width or 3
    local strip, unloaded = findStrip(cx, cy, 0, len, wide)
    if not strip then return false, not unloaded end
    local cell = getCell()
    local truckLen = 10
    pcall(function() truckLen = math.ceil(getScriptManager():getVehicle(spec.script):getExtents():z()) end)
    local dir = strip.alongY and IsoDirections.N or IsoDirections.W
    local half = math.floor(truckLen / 2) + 1
    -- addVehicleDebug turns a vehicle up to 0.2 rad at random: which way it faces is read from the truck itself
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
            if not fwd then return R.finishRig(player, spec, truck, nil, fill) end
            local along = strip.alongY and fwd[2] or fwd[1]
            local facesOut = (atLow and along < 0) or ((not atLow) and along > 0)
            if facesOut or not atLow then
                return R.finishRig(player, spec, truck, fwd, fill)
            end
            pcall(function() truck:permanentlyRemove() end)
        end
    end
    return false
end

function R.finishRig(player, spec, truck, fwd, fill)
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
                -- The call vanilla's attachTrailer command makes on the server; the server then tells the clients.
                -- It returns without an error when an attachment is missing: only getVehicleTowing shows the hitch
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
    fill = spec.fill or fill
    if fill then
        local okF, errF = pcall(fill, truck, trailer, player, spec)
        if not okF then log(spec.script .. ": fill failed: " .. tostring(errF)) end
    end
    log(playerKey(player) .. ": " .. spec.script .. " parked at " .. math.floor(truck:getX()) .. "," .. math.floor(truck:getY()))
    pcall(function()
        local name = getText("IGUI_VehicleName" .. string.gsub(spec.script, "^.*%.", ""))
        HaloTextHelper.addGoodText(player, spec.message or "Your " .. name .. " is parked nearby. Keys are in your pocket.")
    end)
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
            job.rigs = job.rigs or R.rigOrder(job.key)
            local spec = specOf(job.key, job.rigs[1])
            local here = getCell() and getCell():getGridSquare(job.x, job.y, 0)
            if not spec then
                log(pk .. ": this game has no vehicle for " .. tostring(job.key))
                p[pk] = nil
            elseif here then
                local ok, done, noSpace = pcall(R.parkRig, player, spec, job.x, job.y, R.fills[job.key])
                if not ok then log("parking failed: " .. tostring(done)) end
                job.tries = (job.tries or 0) - 1
                if ok and done then
                    local given = ModData.getOrCreate(R.GIVEN)
                    given[spec.script] = (given[spec.script] or 0) + 1
                    p[pk] = nil
                elseif noSpace or job.tries <= 0 then
                    log(pk .. ": no clear space for the " .. tostring(spec.script))
                    table.remove(job.rigs, 1)
                    job.tries = R.TRIES
                    if #job.rigs == 0 then p[pk] = nil end
                end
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
