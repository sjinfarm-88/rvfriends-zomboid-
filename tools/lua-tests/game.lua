local G = { failed = 0, printed = {}, events = {}, modData = {}, calls = {}, server = false, client = false }
local say = print

function print(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    G.printed[#G.printed + 1] = table.concat(parts, "\t")
end

function G.check(ok, what)
    if not ok then G.failed = G.failed + 1 end
    say((ok and "ok    " or "FAIL  ") .. what)
end

function G.same(got, want, what)
    G.check(got == want, what .. (got == want and "" or (": got " .. tostring(got) .. ", expected " .. tostring(want))))
end

function G.logged(text)
    local n = 0
    for _, line in ipairs(G.printed) do
        if line:find(text, 1, true) then n = n + 1 end
    end
    return n
end

function G.finish()
    say(G.failed == 0 and "all passed" or (G.failed .. " FAILED"))
    os.exit(G.failed == 0 and 0 or 1)
end

function G.count(name)
    G.calls[name] = (G.calls[name] or 0) + 1
end

Events = setmetatable({}, { __index = function(events, name)
    local handlers = {}
    G.events[name] = handlers
    local event = { Add = function(handler) handlers[#handlers + 1] = handler end }
    rawset(events, name, event)
    return event
end })

function G.fire(name, ...)
    for _, handler in ipairs(G.events[name] or {}) do handler(...) end
end

ModData = {
    getOrCreate = function(name)
        G.modData[name] = G.modData[name] or {}
        return G.modData[name]
    end,
}

local ourMods = dofile("tools/lua-tests/our_mods.lua")

function getModInfoByID(id)
    local file = io.open((ourMods.folder(id) or "") .. "/42/mod.info")
    if not file then return nil end
    local version = file:read("*a"):match("modversion=([^\r\n]+)")
    file:close()
    return { getModVersion = function() return version end }
end

function isClient() return G.client end
function isServer() return G.server end

G.players, G.vehicles, G.cell = {}, {}, {}
function getNumActivePlayers() return #G.players end
function getSpecificPlayer(i) return G.players[i + 1] end
function getOnlinePlayers() return G.list(G.players) end
function getCell() return G.cell end
function G.cell:getVehicles() return G.set(G.vehicles) end
function G.cell:getGridSquare(x, y, z)
    G.count("getGridSquare")
    return G.square and G.square(x, y, z) or nil
end

local CAREERS = "mods/Careers/RVFCareers/42/media/lua/shared/"
local required = {}
function require(name)
    if name:find("^RVFCareers_") and not required[name] then
        required[name] = true
        dofile(CAREERS .. name .. ".lua")
    end
end

local Square = {}
Square.__index = Square
local function answers(name, answer)
    Square[name] = function(self, other)
        G.count("square")
        local question = other and (name .. " " .. other.x .. "," .. other.y) or name
        self.asked[question] = (self.asked[question] or 0) + 1
        return answer(self, other)
    end
end
answers("isFree", function(sq) return sq.ground ~= "solid" end)
answers("HasStairs", function() return false end)
answers("getRoom", function(sq) return sq.ground == "room" and {} or nil end)
answers("isOutside", function(sq) return sq.ground ~= "room" end)
answers("getVehicleContainer", function() return nil end)
answers("isBlockedTo", function(sq, other) return G.wall ~= nil and G.wall(sq, other) end)
answers("isSomethingTo", function() return false end)
answers("isHoppableTo", function() return false end)

-- ground(x, y) names the square: "open", "solid", "room", or nil for a square that is not loaded
function G.land(ground)
    G.squares = {}
    G.square = function(x, y)
        local key = x .. "," .. y
        if G.squares[key] == nil then
            local kind = ground(x, y)
            G.squares[key] = kind and setmetatable({ x = x, y = y, ground = kind, asked = {}, lookups = 0 }, Square) or false
        end
        local sq = G.squares[key] or nil
        if sq then sq.lookups = sq.lookups + 1 end
        return sq
    end
end

G.seed = 1
function ZombRand(n)
    G.seed = G.seed * 16807 % 2147483647
    return G.seed % n
end

function G.list(items)
    return {
        size = function() return #items end,
        get = function(_, i) return items[i + 1] end,
        isEmpty = function() return #items == 0 end,
    }
end

-- java.util.HashSet as Lua sees it: size and iterator, no get
function G.set(items)
    return {
        size = function() return #items end,
        iterator = function()
            G.count("iterator")
            local at = 0
            return {
                hasNext = function() return at < #items end,
                next = function() at = at + 1; return items[at] end,
            }
        end,
    }
end

function G.container()
    local c = { items = {}, sent = {} }
    function c:AddItem(item)
        if type(item) == "string" then item = G.item(item) end
        self.items[#self.items + 1] = item
        return item
    end
    function c:getItems() return G.list(self.items) end
    function c:setExplored(explored) self.explored = explored end
    function c:Remove(item)
        for i, one in ipairs(self.items) do
            if one == item then table.remove(self.items, i) return end
        end
    end
    function c:getContentsWeight() return #self.items end
    function c:getCapacity() return self.capacity or 1000 end
    function c:types()
        local out = {}
        for i, item in ipairs(self.items) do out[i] = item.fullType end
        return table.concat(out, " ")
    end
    return c
end

-- What the game does to a new vehicle that has a loot table, once it stands: all containers not searched yet are emptied
function G.loot(vehicle)
    for _, part in ipairs(vehicle.parts) do
        local container = part:getItemContainer()
        if container and not container.explored then container.items = { G.item("Base.GroceryBag1") } end
    end
end

G.bags = { ["Base.Toolbox_Mechanic"] = true, ["Base.Bag_BigHikingBag"] = true, ["Base.Briefcase"] = true,
    ["Base.BigTrunk2"] = true }
-- fluid, litres in a new item, capacity: the game makes a jerry can full and a canteen with a random fill
G.fluids = { ["Base.JerryCan"] = { "Petrol", 20, 20 }, ["Base.Canteen"] = { "Water", 0, 1 } }
FluidType = { Petrol = "Petrol", Water = "Water" }

local function fluidContainer(made)
    local fluid = { kind = made[1], litres = made[2] }
    function fluid:getCapacity() return made[3] end
    function fluid:addFluid(kind, litres)
        G.count("addFluid " .. kind)
        self.kind, self.litres = kind, math.min(made[3], self.litres + litres)
    end
    return fluid
end

function sendAddItemToContainer(container, item) container.sent[#container.sent + 1] = item end

G.traits = {}
CharacterStat = { FATIGUE = "fatigue" }
ResourceLocation = { of = function(id) return id end }
CharacterTrait = { get = function(id) return G.traits[id] end }

function G.item(fullType)
    local item = { fullType = fullType, inside = G.bags[fullType] and G.container() or nil,
        fluid = G.fluids[fullType] and fluidContainer(G.fluids[fullType]) or nil }
    function item:getFullType() return self.fullType end
    function item:getItemContainer() return self.inside end
    function item:getFluidContainer() return self.fluid end
    return item
end

function G.player(spec)
    local p = { x = spec.x or 0, y = spec.y or 0, inventory = G.container(), keys = spec.keys or {}, traits = {} }
    local profession = { getName = function() return spec.profession end }
    local descriptor = { getCharacterProfession = function() return profession end }
    function p.inventory:haveThisKeyId(id) return p.keys[id] and {} or nil end
    function p:getDescriptor() return descriptor end
    function p:getInventory() return self.inventory end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getPlayerNum() return spec.num or 0 end
    function p:getUsername() return spec.username end
    function p:getVehicle() return self.vehicle end
    p.stats = { fatigue = 0 }
    function p.stats:get(stat) return self[stat] end
    function p.stats:remove(stat, much) self[stat] = self[stat] - much end
    function p:getStats() return self.stats end
    function p:hasTrait(t) return self.traits[t] == true end
    function p:getCharacterTraits()
        return {
            add = function(_, t) p.traits[t] = true end,
            remove = function(_, t) p.traits[t] = nil end,
        }
    end
    return p
end

function G.part(id, item)
    local part = { id = id, item = item }
    function part:getId() return self.id end
    function part:getInventoryItem() return self.item end
    function part:setInventoryItem(newItem) self.item = newItem end
    function part:getItemContainer() return self.item and self.item.inside or nil end
    function part:isContainer() return false end
    function part:repair() self.repaired = true end
    function part:getLuaFunction(name) return name == "init" and "Test.Init" or nil end
    return part
end

local function vector(x, z)
    return { x = function() return x end, z = function() return z end }
end

-- G.lacks(fullType): the item types this game does not have
G.scripts = {}
function getScriptManager()
    return {
        getVehicle = function(_, name) return G.scripts[name] end,
        FindItem = function(_, name) return not (G.lacks and G.lacks(name)) and {} or nil end,
    }
end

-- long = the body's length; attachments = { name = how far in front of the model }; model = its offset
function G.script(name, long, attachments, model)
    G.scripts[name] = {
        getExtents = function() return vector(0, long) end,
        getModel = function() return { getOffset = function() return vector(0, model or 0) end } end,
        getAttachmentById = function(_, id)
            return attachments[id] and { getOffset = function() return vector(0, attachments[id]) end } or nil
        end,
    }
end

IsoDirections = { N = "N", W = "W" }
Vector3f = { new = function() return {} end }
local FORWARD = { N = vector(0, -1), W = vector(-1, 0) }

function G.vehicle(spec)
    local v = { x = spec.x or 0, y = spec.y or 0, modData = {}, parts = {}, towing = spec.towing }
    local script = { getFullName = function() return spec.script end }
    function v:getDir() return spec.dir end
    function v:getForwardVector() return FORWARD[spec.dir] end
    function v:createVehicleKey() return G.item("Base.CarKey") end
    function v:permanentlyRemove() self.square = nil end
    function v:addPointConstraint(_, trailer, ...)
        if G.hitch then return G.hitch(self, trailer, ...) end
        self.towing = trailer
    end
    for i, id in ipairs(spec.parts or {}) do v.parts[i] = G.part(id) end
    function v:getScript() return script end
    function v:getX() return self.x end
    function v:getY() return self.y end
    function v:getSquare() return self.square end
    function v:getKeyId() return spec.keyId end
    function v:getModData() return self.modData end
    function v:getVehicleTowing() return self.towing end
    function v:getPartCount() return #self.parts end
    function v:getPartByIndex(i) return self.parts[i + 1] end
    function v:getPartById(id)
        for _, part in ipairs(self.parts) do
            if part.id == id then return part end
        end
        return nil
    end
    function v:transmitPartItem() G.count("transmitPartItem") end
    function v:setRust(rust) self.rust = rust end
    function v:transmitRust() end
    function v:setBloodIntensity(side, blood) self.blood = self.blood or {}; self.blood[side] = blood end
    function v:transmitBlood() end
    function v:transmitModData() G.count("transmitModData") end
    function v:updateSkin() end
    return v
end

function instanceItem(fullType) return G.item(fullType) end

G.placed = {}
G.partsOf = {}
function addVehicleDebug(script, dir, _, sq)
    local v = G.vehicle({ script = script, dir = dir, x = sq.x, y = sq.y, parts = G.partsOf[script] })
    v.square = sq
    G.placed[#G.placed + 1] = v
    return v
end

return G
