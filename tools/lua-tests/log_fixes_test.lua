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
local menu = setmetatable({}, { __index = function() return function() end end })
function getPlayerRadialMenu() return menu end
dofile(FIXES .. "client/RVFLogFixes/VehicleMenu.lua")
handlers.OnGameStart()
ISVehicleMenu.showRadialMenuOutside({ getPlayerNum = function() return 0 end }, "passed on")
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
function require() end
dofile(FIXES .. "client/RVFLogFixes/VehicleTab.lua")
local tab = setmetatable({ buttons = { storage = button(), tuningArmor = button() } }, { __index = Vehicle })
tab:layout(100, 50, 1200, 800)
assert(tab.buttons.storage.x == 1160 and tab.buttons.tuningArmor.x == 1010, "the two buttons are not side by side")
print("log fixes: map tiles, vehicle menu and Vehicle tab passed")
