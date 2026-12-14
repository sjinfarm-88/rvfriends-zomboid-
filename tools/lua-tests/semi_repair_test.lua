local G = dofile("tools/lua-tests/game.lua")
require "RVFriendsCareers_Semi"
local R = RVFCareers
local BOXES = { "TruckBedContainer_1", "TruckBedContainer_2", "TruckBedContainer_3" }

local function trailer(x, y)
    return G.vehicle({ script = "Base.SemiTrailerContainer", x = x, y = y, parts = BOXES })
end

local function boxes(t)
    local n = 0
    for _, id in ipairs(BOXES) do
        local item = t:getPartById(id):getInventoryItem()
        if item and item:getFullType() == "Base.LightBulb" then n = n + 1 end
    end
    return n
end

local function minute()
    local ok, err = pcall(G.fire, "EveryOneMinute")
    G.check(ok, "the minute handlers run without an error" .. (ok and "" or (": " .. tostring(err))))
end

local driver = G.player({ profession = "rvf_semidriver", x = 100, y = 100, keys = { [7] = true } })
local bare, farBare, otherBare = trailer(104, 110), trailer(400, 400), trailer(96, 100)
local truck = G.vehicle({ script = "Base.SemiTruck", x = 104, y = 100, keyId = 7, towing = bare })
G.players = { driver }
G.vehicles = {
    G.vehicle({ script = "Base.CarNormal", x = 101, y = 100, keyId = 7 }),
    G.vehicle({ script = "Base.SemiTruck", x = 400, y = 390, keyId = 7, towing = farBare }),
    G.vehicle({ script = "Base.SemiTruck", x = 96, y = 90, keyId = 8, towing = otherBare }),
    truck,
}

minute()
G.same(boxes(bare), 3, "a driver made before the fix gets three boxes on the trailer their own truck tows")
G.same(boxes(farBare) + boxes(otherBare), 0, "a truck far away and a truck with another key get nothing")
G.same(G.logged("container boxes loaded on the trailer at 104,110"), 1, "the loading is logged once")
G.same(G.modData[R.REPAIR_DONE]["p:0"], true, "the driver is marked done in world mod data")

local walks = G.calls.iterator
minute()
G.same(G.calls.iterator, walks, "the next minute does not walk the vehicles for a driver who is done")

local second = trailer(104, 110)
truck.towing = second
minute()
G.same(boxes(second), 0, "a second bare trailer behind the same truck later gets nothing")

G.modData[R.REPAIR_DONE] = {}
local newDriver = G.player({ profession = "rvf_semidriver", x = 100, y = 100, keys = { [7] = true } })
G.players = { newDriver }
R.onNewGame(newDriver, nil)
G.same(G.modData[R.REPAIR_DONE]["p:0"], true, "a new Semi Truck Driver is marked done by the kit")
G.modData[R.PENDING] = {}
walks = G.calls.iterator
minute()
G.same(G.calls.iterator, walks, "so the repair never looks at the vehicles for a new character")
G.same(boxes(second), 0, "and their trailer is left to the parking code")

G.modData[R.REPAIR_DONE] = {}
G.server = true
local loaded = trailer(104, 110)
loaded.modData[R.CONTAINER_DONE] = true
truck.towing = loaded
G.players = { G.player({ profession = "rvf_semidriver", username = "sam", x = 100, y = 100, keys = { [7] = true } }),
              G.player({ profession = "unemployed", username = "kim", x = 100, y = 100, keys = { [7] = true } }) }
minute()
G.same(G.modData[R.REPAIR_DONE]["u:sam"], true, "on a server a driver whose trailer already has our boxes is marked done")
G.same(boxes(loaded), 0, "and that trailer is not loaded a second time")
G.same(G.modData[R.REPAIR_DONE]["u:kim"], nil, "a player of another career is not looked at")

G.modData[R.REPAIR_DONE] = {}
G.server, G.client = false, true
truck.towing = trailer(104, 110)
minute()
G.same(boxes(truck.towing), 0, "a client leaves the repair to the server")

G.finish()
