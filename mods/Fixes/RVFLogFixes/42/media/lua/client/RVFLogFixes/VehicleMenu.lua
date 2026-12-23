-- Viewpoint and RVF Radial read the vehicle menu through a stand-in that answers every unknown name with a function.
-- The game and mods also keep data on the menu and then find a function there; now only real menu functions answer.
local function onlyMenuFunctions(_, name)
    if type(ISRadialMenu[name]) == "function" then return function() end end
    return nil
end

local function wrap(name)
    local show = ISVehicleMenu[name]
    if not show then return end
    ISVehicleMenu[name] = function(player, ...)
        local menu = player and getPlayerRadialMenu(player:getPlayerNum())
        if type(menu) == "table" and type(menu.RVFLogFixesUnknownName) == "function" then
            setmetatable(menu, { __index = onlyMenuFunctions })
            menu.sounds = menu.sounds or {}
        end
        return show(player, ...)
    end
end

Events.OnGameStart.Add(function()
    if not ISVehicleMenu or not ISRadialMenu then return end
    wrap("showRadialMenu")
    wrap("showRadialMenuOutside")
end)
