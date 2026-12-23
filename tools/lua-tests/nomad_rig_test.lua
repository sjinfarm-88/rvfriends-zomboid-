local G = dofile("tools/lua-tests/game.lua")
-- A mod that loads before ours adds a vehicle of its own to the career
RVFCareers = { vehicles = { rvf_nomad = { { script = "Base.EarlyRig", length = 6, width = 3, storage = { "TruckBed" } } } } }
require "RVFCareers_Nomad"
local R = RVFCareers
local CX, CY = 10000, 10000

local said
function getText(key) return key end
HaloTextHelper = { addGoodText = function(_, text) said = text end }

local function scripts()
    local names = {}
    for _, spec in ipairs(R.vehicles.rvf_nomad) do names[#names + 1] = spec.script end
    return table.concat(names, " ")
end
local VANS = "Base.VanSeats_Space Base.VanSeats_Trippy Base.VanSeats_Valkyrie Base.VanSeats_Creature"
G.same(scripts(), "Base.EarlyRig Base.86bounder Base.GridRV Base.DaleChieftainRV " .. VANS,
    "the Nomad's list keeps what another mod added first")

local function has(...)
    G.scripts = {}
    for _, name in ipairs({ ... }) do G.script(name, 7, {}) end
end

has("Base.86bounder", "Base.GridRV", "Base.VanSeats_Space", "Base.VanSeats_Trippy")
G.same(#R.rigOrder("rvf_nomad"), 2, "only vehicles this game has are given, and no van beside a home")

local nomad = G.player({ profession = "rvf_nomad", x = CX + 0.5, y = CY + 0.5 })
G.players = { nomad }
local function start(ground)
    G.land(ground or function() return "open" end)
    G.modData[R.PENDING] = { ["p:0"] = { key = "rvf_nomad", x = CX, y = CY, tries = R.TRIES } }
    G.placed, G.printed, said = {}, {}, nil
    for _ = 1, 40 do
        if G.modData[R.PENDING]["p:0"] then G.fire("EveryOneMinute") end
    end
    return G.placed[#G.placed] and G.placed[#G.placed]:getScript():getFullName()
end

local turns = {}
for i = 1, 8 do
    G.seed = i * 977
    turns[i] = start()
end
local even = true
for i = 1, 7, 2 do even = even and turns[i] ~= turns[i + 1] end
G.check(even, "eight Nomads in one world get the two by turns: " .. table.concat(turns, " "))
local firsts = {}
for i = 1, 20 do
    G.modData[R.GIVEN], G.seed = nil, i * 7919
    firsts[start()] = true
end
G.check(firsts["Base.86bounder"] and firsts["Base.GridRV"], "in a new world the first one is a matter of chance")
G.check(said == "Your IGUI_VehicleNameGridRV is parked nearby. Keys are in your pocket."
    or said == "Your IGUI_VehicleName86bounder is parked nearby. Keys are in your pocket.", "the message names it: " .. tostring(said))
local rig = G.placed[1]
G.check(math.abs(rig.x - CX) > 2 or math.abs(rig.y - CY) > 2, "it is not parked on the player")

SandboxVars = { RVFCareers = { NomadRig = 3 } }
local all = true
for i = 1, 6 do
    G.seed = i * 31
    all = all and start() == "Base.GridRV"
end
G.check(all, "the sandbox setting's pick is given every time")
SandboxVars.RVFCareers.NomadRig = 5
G.check(start() ~= nil, "a pick this game does not have falls back to the others")
SandboxVars = nil

-- A yard of 9 by 4 squares takes the Bounder, not the longer Nomad RV
SandboxVars = { RVFCareers = { NomadRig = 3 } }
local function yard(x, y) return (x >= CX + 5 and x < CX + 14 and y >= CY + 5 and y < CY + 9) and "open" or "solid" end
G.same(start(yard), "Base.86bounder", "no clear space for the long one: the Nomad gets the one that fits")
G.same(G.logged("p:0: no clear space for the Base.GridRV"), 1, "and the log says why")
G.same(start(function() return "solid" end), nil, "nowhere to park: no vehicle")
G.same(G.modData[R.PENDING]["p:0"], nil, "and the job ends")
has("Base.VanSeats_Space", "Base.VanSeats_Trippy")
local van = start()
G.check(van == "Base.VanSeats_Space" or van == "Base.VanSeats_Trippy", "a game without any home on wheels gives a painted van")
SandboxVars = { RVFCareers = { NomadRig = 3 } }
G.check(start():find("^Base.VanSeats_") ~= nil, "also when the settings ask for a home it does not have")
SandboxVars = nil
has()
start()
G.same(G.logged("p:0: this game has no vehicle for rvf_nomad"), 1, "a game without any of them says so")

G.finish()
