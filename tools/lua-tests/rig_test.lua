local G = dofile("tools/lua-tests/game.lua")
require "RVFriendsCareers_Semi"
local R = RVFCareers
local CX, CY = 10000, 10000

local semi = R.vehicles.rvf_semidriver
local function stall(long)
    return function(x, y)
        return (x >= CX - 10 and x < CX - 10 + long and y >= CY + 3 and y < CY + 7) and "open" or "solid"
    end
end
G.land(stall(23))
G.check(R.findStrip(CX, CY, 0, semi.length, semi.width) ~= nil, "the Semi's rig fits a stall of 23 by 4 squares")
G.land(stall(17))
G.check(R.findStrip(CX, CY, 0, semi.length, semi.width) == nil, "and is not put into one of 17 by 4")

G.finish()
