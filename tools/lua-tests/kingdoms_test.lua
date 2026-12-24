local G = dofile("tools/lua-tests/game.lua")
local check, same = G.check, G.same
local ROOT = "mods/Body/RVFKingdoms/42/"
local MEDIA = ROOT .. "media/"

local function read(path)
    local file = io.open(path)
    local text = file and file:read("*a") or ""
    if file then file:close() end
    return text
end

local have = {}
for path in io.popen("cd " .. MEDIA .. " && find . -type f"):lines() do have[path:sub(3):lower()] = true end

local scripts, items, recipes = "", {}, {}
for path in io.popen("ls " .. MEDIA .. "scripts/*.txt"):lines() do scripts = scripts .. read(path) end
for name, body in scripts:gmatch("\n    item (%w+)\n    (%b{})") do items[name] = body end
for name, body in scripts:gmatch("craftRecipe ([%w_]+)\n    (%b{})") do recipes[name] = body end

local names, tips, forge = read(MEDIA .. "lua/shared/Translate/EN/ItemName.json"), read(MEDIA .. "lua/shared/Translate/EN/Tooltip.json"), read(MEDIA .. "lua/shared/Translate/EN/Recipes.json")
local guids, registries = read(MEDIA .. "fileGuidTable.xml"), read(MEDIA .. "registries.lua")

local bad = {}
local function need(ok, what) if not ok then bad[#bad + 1] = what end end

local count = 0
for name, body in pairs(items) do
    count = count + 1
    local function value(key) return body:match("\n%s+" .. key .. " = ([^,]+),") end
    local xml = read(MEDIA .. "clothing/clothingItems/" .. tostring(value("ClothingItem")) .. ".xml")
    need(names:find('"RVFKingdoms.' .. name .. '"', 1, true), name .. ": no name")
    need(tips:find('"' .. tostring(value("Tooltip")) .. '"', 1, true), name .. ": no tooltip")
    need(have[("textures/item_" .. tostring(value("Icon")) .. ".png"):lower()], name .. ": no picture")
    need(recipes[value("Researchablerecipes")], name .. ": no recipe")
    need(guids:find(xml:match("<m_GUID>(.-)</m_GUID>") or "-", 1, true), name .. ": not in the file table")
    for mesh in xml:gmatch("<m_%w*aleModel>media\\(.-)</") do need(have[mesh:gsub("\\", "/"):lower()], name .. ": no model " .. mesh) end
    need(xml:find("m_MaleModel", 1, true) and xml:find("m_FemaleModel", 1, true), name .. ": a body has no model")
    for texture in xml:gmatch("<textureChoices>(.-)</") do need(have["textures/" .. texture:gsub("\\", "/"):lower() .. ".png"], name .. ": no texture " .. texture) end
    local location, floor, other = value("BodyLocation"), value("WorldStaticModel"), value("ClothingItemExtra")
    need(location:find("^base:") or registries:find('"' .. location .. '"', 1, true), name .. ": body location not registered")
    need(not floor or have["models_x/worlditems/clothing/" .. floor:match("%.(.+)"):lower() .. ".x"], name .. ": no floor model")
    need(not other or items[other:match("%.(.+)")], name .. ": the other side is missing")
end
for name, body in pairs(recipes) do
    need(forge:find('"' .. name .. '"', 1, true), name .. ": no name")
    need(items[body:match("outputs%s+{%s+item 1 RVFKingdoms%.(%w+),") or ""], name .. ": makes nothing we have")
end
table.sort(bad)
same(table.concat(bad, "; "), "", count .. " items: names, tooltips, pictures, models, textures and recipes are all there")
check(count > 0, "there are items")

-- Body locations: order, what hides what, with and without RVF Body
local order, exclusive, alt, hidden
local active = {}
function getActivatedMods() return { contains = function(_, id) return active[id] or false end } end
ResourceLocation = { of = function(id) return id end }
ItemBodyLocation = setmetatable({ get = function(id) return id end }, { __index = function(_, name) return name end })
function require() end
local group = {
    getOrCreateLocation = function(_, id) order[#order + 1] = id end,
    indexOf = function(_, id) for i, other in ipairs(order) do if other == id then return i - 1 end end return -1 end,
    moveLocationToIndex = function(self, id, index)
        table.remove(order, self:indexOf(id) + 1)
        table.insert(order, index + 1, id)
    end,
    setExclusive = function(_, a, b) exclusive[a .. ">" .. b] = true end,
    setAltModel = function(_, a, b) alt[a .. ">" .. b] = true end,
    setHideModel = function(_, a, b) hidden[a .. ">" .. b] = true end,
}
BodyLocations = { getGroup = function() return group end }
local function locations(mods)
    order, exclusive, alt, hidden, active = { "SHIRT", "PANTS", "JACKET", "CUIRASS" }, {}, {}, {}, mods
    dofile(MEDIA .. "lua/shared/NPCs/RVFKingdoms_BodyLocations.lua")
end
locations({})
same(table.concat(order, " "):match("SHIRT.-CUIRASS"), "SHIRT PANTS rvfkingdoms:mail rvfkingdoms:kilt JACKET CUIRASS", "mail and skirt go over a shirt and under a jacket")
check(alt["JACKET>rvfkingdoms:mail"] and alt["CUIRASS>rvfkingdoms:cape"], "mail under a jacket and plates under a cape use their closer models")
check(not exclusive["rvfkingdoms:mail>rvfbody:mail"], "without RVF Body nothing of it is asked for")
locations({ RVFBody = true })
check(exclusive["rvfkingdoms:mail>rvfbody:mail"] and exclusive["rvfkingdoms:cape>rvfbody:cloak"], "with RVF Body: one mail shirt and one cape at a time")
check(G.logged("[RVFKingdoms] ") == 2 and G.logged(" ready") == 2, "the ready line is printed")

-- Finds: every piece once in each list, none with the sandbox amount at 0
local function lists() return { list = { MedievalWeapons = { items = {} }, StudioPropShelf = { items = {} }, CrateCostume = { items = {} }, Antiques = { items = {} }, PawnShopCases = { items = {} } } } end
function getScriptManager() return { FindItem = function(_, fullType) return items[fullType:match("%.(.+)")] end } end
ProceduralDistributions, SandboxVars = lists(), { RVFKingdoms = { LootAmount = 1 } }
dofile(MEDIA .. "lua/server/Items/RVFKingdoms_Distributions.lua")
G.fire("OnPreDistributionMerge")
local list, wrong = ProceduralDistributions.list.MedievalWeapons.items, 0
for i = 1, #list, 2 do if type(list[i]) ~= "string" or type(list[i + 1]) ~= "number" or not items[list[i]:match("%.(.+)")] then wrong = wrong + 1 end end
check(#list > 0 and #list % 2 == 0 and wrong == 0, "finds: " .. #list / 2 .. " pieces among medieval weapons, each with a chance")
ProceduralDistributions, SandboxVars = lists(), { RVFKingdoms = { LootAmount = 0 } }
G.fire("OnPreDistributionMerge")
same(#ProceduralDistributions.list.MedievalWeapons.items, 0, "the sandbox setting at 0 puts nothing out")

G.finish()
