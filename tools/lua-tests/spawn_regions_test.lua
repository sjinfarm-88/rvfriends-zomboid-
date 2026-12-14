local G = dofile("tools/lua-tests/game.lua")

HydeCoJobFair = { SPAWNS = {} }
for town = 1, 11 do
    local flat = {}
    for i = 1, town <= 8 and 5 or 4 do
        flat[#flat + 1], flat[#flat + 2], flat[#flat + 3] = 6000 + town * 500 + i, 5000 + town * 700 + i, 0
    end
    HydeCoJobFair.SPAWNS["town" .. town] = { teacher = flat }
end
require "RVFriendsCareers_Semi"
require "RVFriendsCareers_Nomad"
require "RVFriendsCareers_Professor"
local R = RVFCareers

-- Home points per region as on the host PC on 2026-12-13: 17 Spawn Point Overhaul regions, 11 of the game's own.
local HOME_POINTS = { 2293, 1232, 1042, 114, 12, 32, 87, 52, 134, 1061, 68, 178, 151, 117, 83, 66, 138,
                      10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10 }
local regions = {}
for r, count in ipairs(HOME_POINTS) do
    local home = {}
    for i = 1, count do
        home[i] = { posX = 3000 + (i * 7919 + r * 104729) % 12000, posY = 900 + (i * 6151 + r * 1299709) % 14000, posZ = 0 }
    end
    regions[r] = { name = "region " .. r, points = { unemployed = home } }
end

local function nearest(sites, h)
    local best, least = nil, math.huge
    for _, s in ipairs(sites) do
        local d = (s[1] - h.posX) ^ 2 + (s[2] - h.posY) ^ 2
        if d < least then best, least = s, d end
    end
    return best[1] .. "," .. best[2]
end

G.fire("OnSpawnRegionsLoaded", regions)

local added, most, wrong, twice, lastIsFirst = 0, 0, 0, 0, true
for _, region in ipairs(regions) do
    local inRegion = 0
    for key, start in pairs(R.starts) do
        local list, wanted, listed = region.points[key], {}, {}
        for _, h in ipairs(region.points.unemployed) do wanted[nearest(start.sites, h)] = true end
        for i = 1, #list - 1 do
            local at = list[i].posX .. "," .. list[i].posY
            if not wanted[at] then wrong = wrong + 1 end
            if listed[at] then twice = twice + 1 end
            listed[at] = true
        end
        for at in pairs(wanted) do
            if not listed[at] then wrong = wrong + 1 end
        end
        local first, last = list[1], list[#list]
        lastIsFirst = lastIsFirst and last ~= first and last.posX == first.posX and last.posY == first.posY and last.posZ == first.posZ
        inRegion = inRegion + #list
    end
    added, most = added + inRegion, math.max(most, inRegion)
end

G.same(#R.starts.rvf_semidriver.sites + #R.starts.rvf_nomad.sites + #R.starts.rvf_professor.sites, 98, "98 start sites in all")
G.same(wrong, 0, "every list holds exactly the sites nearest to the region's home points")
G.same(twice, 0, "and each of them once")
G.check(lastIsFirst, "the last entry repeats the first, because the server never picks the last one")
G.check(most <= 98 + 3, "at most 101 points are added to one region (" .. most .. " in the biggest)")
G.check(added <= 28 * 101, added .. " points are added to the 28 regions")
G.same(G.logged("career start lists set: 84"), 1, "all 84 lists are set")

G.finish()
