local G = dofile("tools/lua-tests/game.lua")
local MOD = "installer/RVFriendsFixes/42/"
local FILE = MOD .. "media/lua/client/RVFriendsFixes_Barricades.lua"

-- Viewpoint 0.1.7 finds a pack before the game runs with this pattern over a mod's Lua, each argument a
-- quoted string: ModelPacks\s*+[.:]\s*+register\s*+\(([^,()]*+),([^()]*+)\)
local id, path = io.open(FILE):read("*a"):match("ModelPacks%s*[.:]%s*register%s*%(([^,()]*),([^()]*)%)")
local function quoted(text) return text and text:match('^%s*"([^"]*)"%s*$') end
G.same(quoted(id), "RVFriendsFixes", "Viewpoint's scan finds the register call and reads the mod's id")
G.same(quoted(path), "media/rvf_barricades_3d/package.properties", "and the pack's path as a quoted string")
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
G.same(table.concat(handed, "; "), "RVFriendsFixes media/rvf_barricades_3d/package.properties",
    "with Viewpoint the pack is handed over once")
G.same(G.logged("3D barricade pack handed to Viewpoint"), 1, "and the log says so")

G.finish()
