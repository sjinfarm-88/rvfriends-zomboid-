local G = dofile("tools/lua-tests/game.lua")

ItemBodyLocation = setmetatable({ get = function(id) return id end }, { __index = function(_, name) return name end })
ResourceLocation = { of = function(id) return id end }
function moduleDotType(module, name) return name:find(".", 1, true) and name or module .. "." .. name end

local switched = {}
ISInventoryPaneContextMenu = {
    getItemInstance = function()
        return { IsClothing = function() return true end, getBodyLocation = function() return "rvfbody:cloakhood" end }
    end,
    onClothingItemExtra = function(_, extra) switched[#switched + 1] = extra end,
    wearItem = function(item) switched[#switched + 1] = "wear " .. item.name end,
}
dofile("mods/Body/RVFBody/42/media/lua/client/RVFBody_Hood.lua")

local function raise(options, extras, put)
    switched = {}
    local hoodie = {
        getModule = function() return "Base" end,
        getClothingItemExtraOption = function() return options and G.list(options) end,
        getClothingItemExtra = function() return extras and G.list(extras) end,
    }
    local worn = { getLocation = function() return "SWEATER_HAT" end, getItem = function() return hoodie end }
    local player = { getWornItems = function() return G.list({ worn }) end }
    function getSpecificPlayer() return player end
    if put then
        ISInventoryPaneContextMenu.wearItem(put, 0)
    else
        ISInventoryPaneContextMenu.onClothingItemExtra({}, "RVFBody.ElvenCloakHood", player)
    end
    return table.concat(switched, " ")
end

G.same(raise({ "DownHoodie" }, { "HoodieDOWN_WhiteTINT" }), "Base.HoodieDOWN_WhiteTINT RVFBody.ElvenCloakHood", "raising the elven hood lowers a hoodie's hood first")
G.same(raise(nil, nil), "RVFBody.ElvenCloakHood", "a hoodie that has no hood option (Spongie's open jackets) stays as it is")
local function garment(name, place) return { name = name, IsClothing = function() return true end, getBodyLocation = function() return place end } end
G.same(raise({ "DownHoodie" }, { "HoodieDOWN_WhiteTINT" }, garment("cloak", "rvfbody:cloakhood")), "Base.HoodieDOWN_WhiteTINT wear cloak", "putting on a cloak with its hood up lowers a hoodie's hood too")
G.same(raise({ "DownHoodie" }, { "HoodieDOWN_WhiteTINT" }, garment("boots", "SHOES")), "wear boots", "boots leave the hood alone")
G.same(raise({ "DownHoodie" }, { "HoodieDOWN_WhiteTINT" }, { name = "bag", IsClothing = function() return false end }), "wear bag", "and so does a bag")
G.finish()
