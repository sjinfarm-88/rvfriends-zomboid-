local G = dofile("tools/lua-tests/game.lua")
require "RVFCareers_Semi"
local R = RVFCareers
local CX, CY = 10000, 10000

local semi = R.vehicles.rvf_semidriver[1]
local function stall(long)
    return function(x, y)
        return (x >= CX - 10 and x < CX - 10 + long and y >= CY + 3 and y < CY + 7) and "open" or "solid"
    end
end
G.land(stall(23))
G.check(R.findStrip(CX, CY, 0, semi.length, semi.width) ~= nil, "the Semi's rig fits a stall of 23 by 4 squares")
G.land(stall(17))
G.check(R.findStrip(CX, CY, 0, semi.length, semi.width) == nil, "and is not put into one of 17 by 4")

G.script("Base.Tractor", 7, { hook = -2 })
G.script("Base.Wagon", 11, { eye = 7 }, 1)
local driver = G.player({ profession = "test" })
local function park(hitch, names, fill)
    G.land(function() return "open" end)
    G.seed, G.printed, G.placed, G.hitch = 1, {}, {}, hitch
    return R.parkRig(driver, { script = "Base.Tractor", trailer = "Base.Wagon", hitch = names or { "hook", "eye" },
        length = 18, width = 4, fill = fill }, CX, CY)
end

G.same(park(), true, "a truck and its trailer are parked on open ground")
local truck, trailer = G.placed[1], G.placed[2]
local ahead = truck:getForwardVector()
G.check(trailer.x == truck.x - 10 * ahead:x() and trailer.y == truck.y - 10 * ahead:z(),
    "the trailer's origin lies 10 squares behind the truck's, the two hitch points on one square")
G.same(G.logged("trailer Base.Wagon hitched"), 1, "the truck tows the trailer: the log says hitched")

-- BaseVehicle.addPointConstraint returns without an error when it cannot find one of the two attachments
park(function() end)
G.same(G.logged("hitched"), 0, "the truck does not tow the trailer: the log does not say hitched")
G.same(G.logged("trailer Base.Wagon placed, hitch failed: the truck does not tow it"), 1, "it says the hitch failed")

park(function() error("no physics") end)
G.same(G.logged("hitched"), 0, "the hitch call throws: the log does not say hitched")
G.check(G.logged("trailer Base.Wagon placed, hitch failed: ") == 1 and G.logged("no physics") == 1, "it gives the error")

park(nil, { "hook", "ring" })
G.same(G.logged("trailer Base.Wagon left out: attachment ring of Base.Wagon could not be read"), 1,
    "the trailer's script lacks the attachment: the log names it")
G.same(#G.placed, 1, "and only the truck is placed")
park(nil, { "ball", "eye" })
G.same(G.logged("trailer Base.Wagon left out: attachment ball of Base.Tractor could not be read"), 1,
    "the truck's script lacks the attachment: the log names it")

G.same(park(nil, nil, function() error("the kit broke") end), true, "a fill that throws leaves the rig parked")
G.check(G.logged("Base.Tractor: fill failed: ") == 1 and G.logged("the kit broke") == 1, "and the log gives its error")
local stepVan = R.vehicles.rvf_semidriver[2]
G.script("Base.StepVan", 5, { trailer = -2.12 })
G.script("Base.TrailerCover", 2, { trailer = 1.48 }, 0.25)
G.same(table.concat(R.rigOrder("rvf_semidriver"), " "), "Base.StepVan", "without the W900 mod the driver gets the game's step van")
G.script("Base.SemiTruck", 8, {})
G.same(table.concat(R.rigOrder("rvf_semidriver"), " "), "Base.SemiTruck", "and with it the semi alone")
G.partsOf = { ["Base.StepVan"] = { "Engine", "TruckBed" }, ["Base.TrailerCover"] = { "TrailerTrunk" } }
G.land(function() return "open" end)
G.placed, G.hitch, G.printed = {}, nil, {}
R.parkRig(driver, stepVan, CX, CY)
local van, cover = G.placed[#G.placed - 1], G.placed[#G.placed]
G.check(van:getVehicleTowing() == cover and G.logged("trailer Base.TrailerCover hitched") == 1, "the step van tows its trailer")
G.check(van:getPartById("Engine").repaired and cover:getPartById("TrailerTrunk").repaired, "both are made new")
local back = math.max(math.abs(cover.x - van.x), math.abs(cover.y - van.y))
G.check(3 + back + 0.85 <= stepVan.length, "the two fit their strip of " .. stepVan.length .. " squares")
G.partsOf = {}

local filled
park(nil, nil, function(first, second, player) filled = first == G.placed[1] and second == G.placed[2] and player == driver end)
G.same(filled, true, "the fill gets the truck, the trailer and the player")
G.same(G.logged("fill failed"), 0, "a fill that works logs no failure")

G.finish()
