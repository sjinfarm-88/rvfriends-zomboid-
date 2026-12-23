local G = dofile("tools/lua-tests/game.lua")

-- Listed by running game 42.23's own Lua engine on its own stdlib.lua: what ordinary Lua has and the game does not
local MISSING = {}
for name in ("next xpcall loadfile dofile load gcinfo newproxy debug module io package"):gmatch("%S+") do MISSING[name] = true end
local LIBRARIES = {
    table = "concat insert remove newarray pairs isempty wipe ipairs iter sort",
    string = "sub char byte lower upper reverse format find match gsub trim split sort contains len rep gmatch",
    math = "pi huge abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log log10 modf pow rad sin sinh "
        .. "sqrt tan tanh max min",
    os = "date difftime time",
}
-- Reported 2026-12-23; take a line out once its file is fixed
local KNOWN = {
    ["mods/Body/RVFBody/42/media/lua/server/RVFBody_Server.lua next"] = true,
    ["mods/Body/RVFBody/42/media/lua/client/RVFBody_Moodles.lua next"] = true,
}

local members = {}
for library, names in pairs(LIBRARIES) do
    for name in names:gmatch("%S+") do members[library .. "." .. name] = true end
end

local function missingFrom(path)
    local found, library = {}, nil
    local listing = io.popen("luac5.1 -p -l '" .. path .. "'")
    for line in listing:lines() do
        local global = line:match("GETGLOBAL.*; (%S+)$")
        local member = library and line:match("GETTABLE.*\"([%a_][%w_]*)\"%s*$")
        if global and MISSING[global] then found[#found + 1] = global end
        if member and not members[library .. "." .. member] then found[#found + 1] = library .. "." .. member end
        library = global and LIBRARIES[global] and global or nil
    end
    listing:close()
    return found
end

local sample = os.tmpname()
local file = io.open(sample, "w")
file:write("local t = {}\nif next(t) then print(t.next) end\nlocal n = math.random(3) + math.floor(2.5)\n",
    "local next = 1\nprint(next, table.isempty(t), 'xpcall') -- dofile\n")
file:close()
G.same(table.concat(missingFrom(sample), " "), "next math.random", "the check finds a missing function and not a field, a local or a word in text")
os.remove(sample)

local files, broken = 0, {}
local pipe = io.popen("find mods -name '*.lua' | sort")
for path in pipe:lines() do
    files = files + 1
    for _, name in ipairs(missingFrom(path)) do
        local use = path .. " " .. name
        if not KNOWN[use] then broken[#broken + 1] = use end
    end
end
pipe:close()
G.check(files > 100, files .. " Lua files of our mods read")
G.same(table.concat(broken, ", "), "", "none calls a Lua function that the game's engine does not have")
G.finish()
