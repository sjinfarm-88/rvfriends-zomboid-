local G = dofile("tools/lua-tests/game.lua")
local MEDIA = "mods/Body/RVFBody/42/media/"

local function read(path)
    local file = io.open(MEDIA .. path)
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

local function lowestPoint(mesh)
    local lowest = math.huge
    for y in mesh:match("\n Mesh [%w_]+ {\n%d+;(.-)MeshNormals"):gmatch("\n%s*[%-%d%.]+;([%-%d%.]+);[%-%d%.]+;[,;]") do
        lowest = math.min(lowest, tonumber(y))
    end
    return lowest
end

local models, off = {}, {}
for name, body in read("scripts/rvfbody_elven_floor.txt"):gmatch("model (%w+[_%w]*)\n    (%b{})") do
    models[name] = body
    local mesh = read("models_X/" .. body:match("mesh = ([%w_/]+),") .. ".x")
    if not mesh or math.abs(lowestPoint(mesh)) > 0.002 then off[#off + 1] = name end
    if body:find("texture", 1, true) then off[#off + 1] = name .. " names a texture" end
end
G.same(table.concat(off, " "), "", "every floor model has its mesh, rests on the floor and leaves the texture to the piece")

local pieces, flat = 0, {}
for _, script in ipairs({ "rvfbody_elven_armour.txt", "rvfbody_elven_lineages.txt", "rvfbody_elven_plate.txt" }) do
    for name, body in read("scripts/" .. script):gmatch("\n    item (Elven%w+)\n    (%b{})") do
        if body:find("ClothingItem =", 1, true) and not name:find("Helm", 1, true) then
            pieces = pieces + 1
            if not models[body:match("WorldStaticModel = RVFBody%.([%w_]+),") or ""] then flat[#flat + 1] = name end
        end
    end
end
G.same(pieces, 48, "the armour pieces besides the helms")
G.same(table.concat(flat, " "), "", "every one of them lies on the floor as a model, not as a flat picture")
G.finish()
