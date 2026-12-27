local G = dofile("tools/lua-tests/game.lua")
require "RVFCareers_Spawn"
local R = RVFCareers
local CX, CY = 10000, 10000

local function scattered(share)
    return function(x, y)
        local h = (x * 73856093 + y * 19349663 + 83492791) % 1000003
        return (h % 10000) < share * 10000 and "solid" or "open"
    end
end
local function lattice(m)
    return function(x, y) return (x + y) % m == 0 and "solid" or "open" end
end
local function town(x, y)
    if x % 30 < 22 and y % 30 < 22 then return "room" end
    return (x % 6 == 0 and y % 6 == 0) and "solid" or "open"
end

local function search(ground, len, wide)
    G.land(ground)
    G.seed, G.calls = 1, {}
    local strip, unloaded = R.findStrip(CX, CY, 0, len, wide)
    local found = strip and ((strip.x - CX) .. "," .. (strip.y - CY) .. (strip.alongY and " alongY" or " alongX")) or "none"
    return found, unloaded
end

local function askedOnce()
    for _, sq in pairs(G.squares) do
        if sq then
            if sq.lookups ~= 1 then return false end
            for _, times in pairs(sq.asked) do
                if times ~= 1 then return false end
            end
        end
    end
    return true
end

-- The answers are those of the search before it kept what it had asked (commit b4cbd54), on the same ground.
local CASES = {
    { "every square blocked", function() return "solid" end, 26, 4, "none", 12000 },
    { "one square in ten blocked", scattered(0.10), 26, 4, "none", 12000 },
    { "a blocked square on every 29th diagonal", lattice(29), 26, 4, "none", 12000 },
    { "one square in five blocked, short strip", scattered(0.20), 9, 4, "none", 12000 },
    { "a blocked square on every 12th diagonal, short strip", lattice(12), 9, 4, "none", 12000 },
    { "open ground", function() return "open" end, 26, 4, "-2,-2 alongX", 150 },
    { "town blocks, long strip", town, 26, 4, "-12,-12 alongY", 1000 },
    { "town blocks, short strip", town, 9, 4, "-12,-12 alongY", 1000 },
}
for _, case in ipairs(CASES) do
    local name, ground, len, wide, want, most = case[1], case[2], case[3], case[4], case[5], case[6]
    local found, unloaded = search(ground, len, wide)
    G.same(found, want, name .. ": the strip found")
    G.check(askedOnce(), name .. ": every square is fetched once and no ground or edge test is repeated")
    G.check(G.calls.getGridSquare <= most, name .. ": " .. G.calls.getGridSquare .. " squares fetched, at most " .. most)
    if found == "none" then G.same(unloaded, false, name .. ": every square was loaded") end
end

local _, unloaded = search(function(x, y) return x < CX + 40 and "solid" or nil end, 26, 4)
G.same(unloaded, true, "a search that meets squares that are not loaded says so")

local function pendingJob(ground)
    G.land(ground)
    G.modData[R.PENDING] = { ["p:0"] = { key = "test", x = CX, y = CY, tries = R.TRIES } }
    G.printed, G.calls = {}, {}
end
G.script("Base.Test", 5, {})
R.registerVehicle("test", { script = "Base.Test", length = 26, width = 4 })
G.players = { G.player({ profession = "test" }) }

pendingJob(function() return "solid" end)
G.fire("EveryOneMinute")
G.same(G.modData[R.PENDING]["p:0"], nil, "no clear space on loaded ground: the job is dropped after one search")
G.same(G.logged("p:0: no clear space for the Base.Test"), 1, "and the log says so once")
local fetched = G.calls.getGridSquare
G.fire("EveryOneMinute")
G.same(G.calls.getGridSquare, fetched, "the next minute searches nothing")

pendingJob(function(x, y) return x < CX + 40 and "solid" or nil end)
G.fire("EveryOneMinute")
G.same(G.modData[R.PENDING]["p:0"].tries, R.TRIES - 1, "squares not loaded yet: the job is kept for another try")
for _ = 2, R.TRIES do G.fire("EveryOneMinute") end
G.same(G.modData[R.PENDING]["p:0"], nil, "and dropped after " .. R.TRIES .. " tries")
G.same(G.logged("no clear space"), 1, "with one line in the log")

G.finish()
