local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Vehicles/RVFRoadworthy/42/"

function require() end
RVFRW = { readings = function() return "readings" end, driving = function() return "driving" end, placeActions = function() return {} end, house = function() return "house" end }
dofile(ROOT .. "media/lua/shared/RVFRoadworthy/Api.lua")
G.same(RVFRoadworthy.house({}, nil, nil), "house", "a hosted server, which loads no client files, still tells the coach about its rooms")
dofile(ROOT .. "media/lua/client/RVFRoadworthy_Api.lua")
G.same(RVFRoadworthy.readings({}, nil, nil), "readings", "other mods read the gauges")
G.same(RVFRoadworthy.driving({}, nil, nil), "driving", "and what wear does to the driving")
G.check(type(RVFRoadworthy.placeActions({}, "engine")) == "table", "and the work at a place")

local files = io.popen('find "' .. ROOT .. '" -name "*.lua" -o -name "*.java"')
local named = {}
for path in files:lines() do
    for line in io.lines(path) do
        local global = line:match("^(%w*[Rr]oadworthy[%w_]*)%s*=") or line:match("^function (%w*[Rr]oadworthy[%w_]*)") or line:match('@LuaMethod%(name = "([%w_]*[Rr]oadworthy[%w_]*)"')
        if global and not path:find("Api.lua", 1, true) then named[#named + 1] = global end
    end
end
files:close()
G.same(table.concat(named, " "), "", "no other global carries the name, since Project A-Life wraps those")

G.finish()
