local G = dofile("tools/lua-tests/game.lua")
local ourMods = dofile("tools/lua-tests/our_mods.lua")

local MOD = "mods/Vehicles/RVFRoadworthy/42/"
local function read(path)
    local file = io.open(MOD .. path, "rb")
    if not file then return nil end
    local all = file:read("*a")
    file:close()
    return all
end
local function has(path) return ourMods.has("RVFRoadworthy", "42/" .. path) end

RVFRW = nil
function require() end
for _, name in ipairs({ "Kinds", "Air", "Schedule" }) do dofile(MOD .. "media/lua/shared/RVFRoadworthy/" .. name .. ".lua") end
local scripts = read("media/scripts/RVFRoadworthy_items.txt")
local names, tips = read("media/lua/shared/Translate/EN/ItemName.json"), read("media/lua/shared/Translate/EN/Tooltip.json")

local MADE_IN_PLAY = { LooseEngine = true, EnginePallet = true, TwoPostLift = true, TwoPostLiftArms = true, LiftColumn = true, LiftArms = true, LiftPump = true }
local items, wrong = {}, {}
local function need(there, what) if not there then wrong[#wrong + 1] = what end end
for item, body in scripts:gmatch("item (%w+)%s*(%b{})") do
    items[item] = true
    need(item == "LooseEngine" or body:find("WorldStaticModel = RVFRoadworthy." .. item, 1, true), item .. " has no model")
    need(has("media/textures/Item_" .. body:match("Icon = ([%w_]+)") .. ".png"), item .. " has no icon")
    need(names:find('"RVFRoadworthy.' .. item .. '"', 1, true), item .. " has no name")
    need(tips:find('"' .. body:match("Tooltip = ([%w_]+)") .. '"', 1, true), item .. " has no tooltip")
end
for model, body in scripts:gmatch("model (%w+)%s*(%b{})") do
    need(has("media/models_X/" .. body:match("mesh = ([%w_/]+)") .. ".x"), model .. " has no mesh")
    need(has("media/textures/" .. body:match("texture = ([%w_/]+)") .. ".png"), model .. " has no texture")
end
G.same(table.concat(wrong, ", "), "", "every item has its name, tooltip, icon, model and texture")

local taught = {}
for recipe in scripts:gmatch("LearnedRecipes = ([^,]+),") do taught[recipe] = true end
for manual, recipe in pairs(RVFRW.MANUALS) do
    need(taught[recipe], "nothing teaches " .. recipe)
    need(items[RVFRW.MANUAL_ITEMS[manual]], "no manual for " .. manual)
end

local function known(type) return not type:find("^RVFRoadworthy%.") or items[type:sub(15)] end
for id, service in pairs(RVFRW.SERVICES) do
    for _, tool in ipairs(service.tools or {}) do need(known(tool), id .. " needs " .. tool) end
    for _, item in ipairs(service.items or {}) do need(known(item[1]), id .. " needs " .. item[1]) end
    for _, fill in pairs(service.fill or {}) do need(known(fill[1]), id .. " needs " .. fill[1]) end
    for kind in pairs(service.fill and service.on or {}) do
        need(service.fill[kind] or service.fill[RVFRW.KINDS[kind].brakes], id .. " does not say what fills a " .. kind)
    end
end
G.same(table.concat(wrong, ", "), "", "every job asks for things that exist")

local lists = setmetatable({}, { __index = function(all, name) all[name] = { items = {} } return all[name] end })
ProceduralDistributions = { list = lists }
VehicleDistributions = { MechanicTruckBed = { items = {} }, MechanicGloveBox = { items = {} }, TrunkHeavy = { items = {} } }
dofile(MOD .. "media/lua/server/Items/RVFRoadworthy_Distributions.lua")
local found = {}
for _, list in pairs(lists) do
    for i = 1, #list.items, 2 do found[list.items[i]] = (found[list.items[i]] or 0) + list.items[i + 1] end
end
for item in pairs(items) do need(MADE_IN_PLAY[item] or (found["RVFRoadworthy." .. item] or 0) > 0, item .. " can't be found anywhere") end
for item in pairs(found) do need(known(item), "loot names " .. item) end
G.same(table.concat(wrong, ", "), "", "every item can be found in the world")
local pack = read("media/rvf_roadworthy_3d/package.properties")
for tile = 0, 3 do
    local model = pack:match("bind%.rvf_roadworthy_01_" .. tile .. "=([%w_]+),")
    local file = model and pack:match("model%." .. model .. "=([%w_.]+)")
    need(file and has("media/rvf_roadworthy_3d/" .. file), "pump tile " .. tile .. " has no 3D model")
end
local handed = read("media/lua/client/RVFRoadworthy_Pump3D.lua"):match('ModelPacks%.register%("RVFRoadworthy", "([^"]+)"%)')
need(handed and read(handed), "Viewpoint is not handed the pumps")
local info = read("mod.info")
need(info:find("\npack=RVFRoadworthy\n") and read("media/texturepacks/RVFRoadworthy.pack"), "the flat pump pictures don't load")
need(info:find("\ntiledef=RVFRoadworthy %d+\n") and (read("media/RVFRoadworthy.tiles") or ""):find("fuelAmount\n20000\n", 1, true), "the pump tiles don't load")
G.same(table.concat(wrong, ", "), "", "the diesel pumps have their tiles, pictures and 3D models")

G.finish()
