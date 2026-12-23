local FIXES = "mods/Fixes/RVFLogFixes/42/media/lua/"
local handlers = {}
Events = setmetatable({}, { __index = function(_, name)
    return { Add = function(f) handlers[name] = f end }
end })

local function list(items) return { size = function() return #items end, get = function(_, i) return items[i + 1] end } end

local function entity(module, name, tiles)
    return { getName = function() return name end, getModuleName = function() return module end,
             getComponentScriptFor = function() return { getAllTileNames = function() return list(tiles) end } end }
end

local function tile(name)
    local flags = { mark = true, EntityScriptName = name }
    return { getProperties = function()
        return { has = function(_, k) return flags[k] ~= nil end, get = function(_, k) return flags[k] end,
                 unset = function(_, k) flags[k] = nil end }
    end, flags = flags }
end

local tiles = { lift = tile("Lift"), table = tile("Table"), taken = tile("Other") }
IsoFlagType, ComponentType = { EntityScript = "mark" }, { SpriteConfig = 1 }
function getSprite(name) return tiles[name] end
function getScriptManager()
    return { getAllGameEntities = function() return list({ entity("Base", "Table", { "table" }),
                 entity("SomeMod", "Lift", { "lift", "taken", "gone" }) }) end,
             getGameEntityScript = function(_, name) return name == "Table" and {} or nil end }
end
dofile(FIXES .. "shared/RVFLogFixes/MapEntities.lua")
handlers.OnLoadedTileDefinitions()
assert(not tiles.lift.flags.mark and not tiles.lift.flags.EntityScriptName, "a mod's tile keeps its mark")
assert(tiles.table.flags.mark and tiles.taken.flags.mark, "a tile of the game or another entity lost its mark")

ISRadialMenu = { addSlice = function() end, setX = function() end, title = "text" }
local seen
ISVehicleMenu = { showRadialMenuOutside = function(_, extra) seen = extra end }
function ISVehicleMenu.showRadialMenu(player)
    getPlayerRadialMenu(player:getPlayerNum()).sounds.undisplay = "UIVehicleMenuClose"
end
local menu = setmetatable({}, { __index = function() return function() end end })
function getPlayerRadialMenu() return menu end
dofile(FIXES .. "client/RVFLogFixes/VehicleMenu.lua")
handlers.OnGameStart()
ISVehicleMenu.showRadialMenuOutside({ getPlayerNum = function() return 0 end }, "passed on")
ISVehicleMenu.showRadialMenu({ getPlayerNum = function() return 0 end })
assert(menu.sounds.undisplay == "UIVehicleMenuClose", "the menu has no place for its closing sound")
assert(seen == "passed on", "the game's own menu was not called")
assert(menu.mxmsTank == nil and menu.title == nil, "unknown names still answer")
assert(menu.setX and not menu:setX(1), "a real menu function no longer answers")

local function button() return { layout = function(self, x) self.x = x end } end
local Vehicle = { tuningCompatInstalled = true }
function Vehicle:layout()
    for _, key in ipairs({ "sit", "storage", "mechanics", "tuningArmor" }) do self.buttons[key]:layout(0) end
end
local theme = { px = function(n) return n end, fontHeight = function() return 20 end, font = function() end }
ViewpointUI = { Screens = { Vehicle = Vehicle }, UI = { Theme = theme } }
function getActivatedMods() return { contains = function() return true end } end
local updated = {}
local VLS = { Generator = { update = function(vehicle) updated[#updated + 1] = vehicle.name end,
    hasMoved = function(vehicle) return vehicle:getController().moving end } }
function require(name) return name == "VLS_Config" and VLS or nil end
dofile(FIXES .. "client/RVFLogFixes/VehicleTab.lua")
local tab = setmetatable({ buttons = { storage = button(), tuningArmor = button() } }, { __index = Vehicle })
tab:layout(100, 50, 1200, 800)
assert(tab.buttons.storage.x == 1160 and tab.buttons.tuningArmor.x == 1010, "the two buttons are not side by side")
dofile(FIXES .. "shared/RVFLogFixes/LivingGenerator.lua")
VLS.Generator.update({ name = "loading", getController = function() end })
VLS.Generator.update({ name = "parked", getController = function() return {} end })
assert(#updated == 1 and updated[1] == "parked", "the generator check ran on a vehicle without physics")
local dock = { vx = 10, vy = 20, z = 0 }
local function at(x, controller)
    return { getController = function() return controller end, getX = function() return x end,
             getY = function() return 20 end, getZ = function() return 0 end }
end
assert(not VLS.Generator.hasMoved(at(10), dock), "a loading vehicle in its place counts as moved")
assert(VLS.Generator.hasMoved(at(12), dock), "a loading vehicle elsewhere counts as in its place")
assert(VLS.Generator.hasMoved(at(10, { moving = true }), dock), "the mod's own check no longer runs")
local reloaded, kept = {}
function reloadLuaFile(name) return name == "labels" and function() return "Muldraugh" end or nil end
kept = dofile(FIXES .. "shared/RVFLogFixes/LuaFileResult.lua")
function require(name)
    if name == "RVFLogFixes/LuaFileResult" then return kept end
    local original = reloadLuaFile
    function reloadLuaFile(fileName)
        original(fileName)
        reloaded[#reloaded + 1] = fileName
    end
end
dofile(FIXES .. "server/RVFLogFixes/HandOnResult.lua")
local labels = reloadLuaFile("labels")
assert(labels and labels() == "Muldraugh", "a reloaded file's result is lost")
assert(reloadLuaFile("objects") == nil, "a file without a result got the one before it")
assert(#reloaded == 2, "Yet Another PZ Lib no longer hears of reloaded files")
print("log fixes: map tiles, vehicle menu, Vehicle tab, generators and reloaded files passed")
