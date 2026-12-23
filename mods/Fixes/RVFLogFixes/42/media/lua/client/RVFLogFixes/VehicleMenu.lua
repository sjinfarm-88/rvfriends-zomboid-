-- Viewpoint and RVF Radial read the vehicle menu through a stand-in that answers every unknown name with a function.
-- Mods that keep data on the menu (MXMS Road Lib's tanks) then find a function there; now only real menu functions answer.
local function onlyMenuFunctions(_, name)
    if type(ISRadialMenu[name]) == "function" then return function() end end
    return nil
end

local function install()
    if not ISVehicleMenu or not ISVehicleMenu.showRadialMenuOutside or not ISRadialMenu then return end
    local show = ISVehicleMenu.showRadialMenuOutside
    function ISVehicleMenu.showRadialMenuOutside(player, ...)
        local menu = player and getPlayerRadialMenu(player:getPlayerNum())
        if type(menu) == "table" and type(menu.RVFLogFixesUnknownName) == "function" then
            setmetatable(menu, { __index = onlyMenuFunctions })
        end
        return show(player, ...)
    end
end

Events.OnGameStart.Add(install)
