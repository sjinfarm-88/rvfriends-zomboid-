local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Fixes/RVFBarricades/42/"
local FILE = MOD .. "media/lua/client/RVFBarricades_MetalFurniture.lua"

local id, path = io.open(FILE):read("*a"):match("ModelPacks%s*[.:]%s*register%s*%(([^,()]*),([^()]*)%)")
local function quoted(text) return text and text:match('^%s*"([^"]*)"%s*$') end
G.same(quoted(id), "RVFBarricades", "Viewpoint's scan finds the register call and reads the mod's id")
G.same(quoted(path), "media/rvf_metal_furniture_3d/package.properties", "and the pack's path as a quoted string")
G.check(io.open(MOD .. tostring(quoted(path))) ~= nil, "that path is a file of the mod")

dofile(FILE)
G.same(#G.printed, 0, "without Viewpoint the file does nothing")

local handed = {}
Viewpoint = { ModelPacks = { register = function(mod, manifest)
    handed[#handed + 1] = mod .. " " .. manifest
    return true
end } }
G.fire("OnGameBoot")
G.fire("OnGameStart")
G.same(table.concat(handed, "; "), "RVFBarricades media/rvf_metal_furniture_3d/package.properties",
    "with Viewpoint the pack is handed over once")
G.same(G.logged("3D metal furniture pack handed to Viewpoint"), 1, "and the log says so")

local function reach(model)
    local low, high = { 9, 9, 9 }, { -9, -9, -9 }
    for line in io.lines(MOD .. "media/rvf_metal_furniture_3d/" .. model .. ".obj") do
        local x, y, z = line:match("^v%s+(%S+)%s+(%S+)%s+(%S+)")
        for axis, value in ipairs({ tonumber(x), tonumber(y), tonumber(z) }) do
            low[axis], high[axis] = math.min(low[axis], value), math.max(high[axis], value)
        end
    end
    return low, high
end
local EDGE = 0.4995
for model, sides in pairs({
    counter_S = { "-x", "+x" }, counter_N = { "-x", "+x" }, counter_E = { "-y", "+y" }, counter_W = { "-y", "+y" },
    counter_corner_SE = { "-x", "-y" }, counter_corner_SW = { "+x", "-y" },
    counter_corner_NE = { "-x", "+y" }, counter_corner_NW = { "+x", "+y" },
}) do
    local low, high = reach(model)
    for _, side in ipairs(sides) do
        local axis = side:sub(2) == "x" and 1 or 2
        local edge = side:sub(1, 1) == "+" and high[axis] or -low[axis]
        G.check(edge >= EDGE, model .. " reaches the " .. side .. " edge of its square, so neighbours join")
    end
end

G.finish()
