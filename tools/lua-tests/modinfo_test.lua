local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Careers/RVFCareers/42/"

local function has(line, key) return line:find(key, 1, true) ~= nil end

-- ChooseGameInfo takes a line as require= only when it holds none of name=, poster= and description=
local required = {}
for line in io.lines(MOD .. "mod.info") do
    if has(line, "require=") and not (has(line, "name=") or has(line, "poster=") or has(line, "description=")) then
        local ids = line:gsub("require=", ""):gsub("\\", "")
        for id in ids:gmatch("[^,]+") do required[#required + 1] = id end
    end
end

local function requires(space)
    for _, id in ipairs(required) do
        if id:lower() == space then return true end
    end
    return false
end

local named = {}
local scripts = io.popen("ls " .. MOD .. "media/scripts/*.txt")
for path in scripts:lines() do
    for line in io.lines(path) do
        for space, name in line:gmatch("([%a_][%w_]*):([%a_][%w_]*)") do
            if space ~= "base" and space ~= "rvfriendscareers" then named[space] = space .. ":" .. name end
        end
    end
end
scripts:close()

G.same(#required, 0, "RVF Careers works in a game without any other mod")
G.same(next(named), nil, "its scripts name no profession or trait of another mod")
for space, id in pairs(named) do
    G.check(requires(space), "the scripts name " .. id .. ": mod.info requires the mod " .. space)
end

local at = {}
local list = io.open("installer/playset-mods.txt"):read("*a")
local n = 0
for id in list:gmatch("[^;%s]+") do
    n = n + 1
    at[id] = n
end
for _, id in ipairs(required) do
    G.check(at[id] ~= nil and at[id] < at.RVFCareers,
        "the required mod " .. id .. " is on the setup's mod list, above RVFCareers")
end

G.finish()
