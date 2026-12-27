-- The server's side of the seat belts: who is belted, what a crash still does, and the belt's own bruise.
local GAME = dofile("tools/lua-tests/game.lua")
local check = GAME.check
local handlers = {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end }
    rawset(t, k, e)
    return e
end })
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end
function isClient() return false end
function isServer() return false end
function getText(k) return k end
function instanceof(o, class) return (o.cls or "IsoPlayer") == class end
HaloTextHelper = { addBadText = function() end }
SandboxVars = {}
BodyPartType = { Torso_Upper = "Torso_Upper", Torso_Lower = "Torso_Lower" }
local stored = {}
ModData = { getOrCreate = function(k) stored[k] = stored[k] or {}; return stored[k] end }
local hour, rolls = 100, {}
function getGameTime() return { getWorldAgeHours = function() return hour end } end
function ZombRand() return table.remove(rolls, 1) or 99 end
local function part()
    local o = { pain = 0, frac = 0 }
    function o:getAdditionalPain() return self.pain end
    function o:setAdditionalPain(v) self.pain = v end
    function o:getFractureTime() return self.frac end
    function o:setFractureTime(v) self.frac = v end
    return o
end
local survived = 50
local G = { parts = { Torso_Upper = part(), Torso_Lower = part() }, getUsername = function() return "rider" end, isDead = function() return false end,
    getHoursSurvived = function() return survived end }
function G:getBodyDamage() return { getBodyPart = function(_, id) return G.parts[id] end } end
function getNumActivePlayers() return 1 end
function getSpecificPlayer() return G end
local real = require
function require(name) return dofile("mods/Vehicles/RVFSeatBelts/42/media/lua/shared/" .. name .. ".lua") end
dofile("mods/Vehicles/RVFSeatBelts/42/media/lua/server/RVFSeatBelts_Server.lua")
require = real
local B = RVFSeatBelts
fire("OnInitGlobalModData")
local function rec() return stored.RVFSeatBelts.rider or {} end

local seatOfG, carName = 0, "93fordTaurus"
local seatIds = { "FrontLeft", "FrontRight", "RearLeft" }
local car = { getSeat = function() return seatOfG end, getScript = function() return { getName = function() return carName end,
    getPassengerCount = function() return #seatIds end, getPassenger = function(_, i) return { getId = function() return seatIds[i + 1] end } end } end }
G.getVehicle = function() return car end
check(B.crashDamage(G, 40) == 40, "no belt on: the crash hurts in full")
fire("OnClientCommand", B.MODULE, "belt", G, { on = true })
check(rec().seat == 0 and B.worn(G) == "shoulder", "buckling is kept on the server with the seat")
local function harm(d) return (d > 70 and 2.5 or d > 40 and 1.5 or 1) * (d - 7.5) end
local function left(d, zone) return harm(B.crashDamage(G, d, zone)) / harm(d) end
for _, d in ipairs({ 30, 40, 45, 60 }) do
    check(math.abs(left(d) - 0.5) < 0.1, "belted: half the harm of a crash of " .. d .. ", counting the body parts it hits")
end
check(math.abs(left(40, "left") - 0.79) < 0.01, "21% less from the side")
RVFCrash = { now = { zone = "left" } }
check(math.abs(left(40) - 0.79) < 0.01, "RVF Road Physics tells where the car was hit")
RVFCrash = nil
check(math.abs(left(80) - 0.5) < 0.05 and B.crashDamage(G, 12) == 6, "and for the hardest and the lightest crashes")
check(B.crashDamage({ cls = "IsoZombie" }, 40) == 40, "only players are judged by a belt")
check(math.abs(B.concussionShare(G) - 0.33) < 0.001, "a shoulder belt leaves a third of the concussion risk")
rolls = { 0 }
fire("OnPlayerGetDamage", G, "CARCRASHDAMAGE", 45)
check(rec().bruise and rec().bruise.part == "Torso_Upper", "the belt bruises the chest")
fire("EveryOneMinute")
check(G.parts.Torso_Upper.pain > 20 and G.parts.Torso_Upper.pain <= 25, "the bruise hurts for a day")
rec().bruise.ends = 100
fire("EveryOneMinute")
check(rec().bruise == nil, "the bruise ends")
G.parts.Torso_Upper.pain = 0
rolls = { 99, 0, 5 }
fire("OnPlayerGetDamage", G, "CARCRASHDAMAGE", 60)
check(G.parts.Torso_Upper.frac == 25, "a hard crash can crack a rib under the belt")
G.parts.Torso_Upper.frac = 0
seatOfG = 1
check(B.worn(G) == nil and B.crashDamage(G, 40) == 40, "another seat: that belt is not on")
fire("OnClientCommand", B.MODULE, "belt", G, { on = false })
check(rec().seat == nil, "unbuckled")
carName = "CarSmashedNormal"
fire("OnClientCommand", B.MODULE, "belt", G, { on = true })
check(rec().seat == nil, "a wreck has no belt to buckle")
carName = "93fordTaurus"
fire("OnClientCommand", B.MODULE, "belt", G, { on = true })
survived = 1
fire("EveryOneMinute")
check(rec().seat == nil, "a new character starts without the old one's belt")
B.setBelts("93fordTaurus", { FrontLeft = "lap" })
check(B.beltFor(car, 0) == "lap" and B.beltFor(car, 1) == nil, "a vehicle mod can name its own belts")
for _, t in ipairs({ { "CarNormal", "RearLeft", 2, "shoulder" }, { "87fordB700", "RearLeft", 2, "lap" }, { "fhq57BelAir", "FrontLeft", 0, nil },
    { "fhq93Ranger", "Middle", 1, "lap" }, { "SemiTruck", "FrontLeft", 0, "lap" }, { "TRV_TourCoach", "FrontLeft", 0, "lap" },
    { "TRV_TourCoach", "FrontRight", 1, nil }, { "ConstelarMotorhome", "RearLeft", 2, "lap" }, { "65banshee400", "FrontRight", 1, "lap" },
    { "49powerWagon", "FrontLeft", 0, nil }, { "04vwTouran", "FrontLeft", 0, "shoulder" }, { "ATASchoolBus", "FrontRight", 1, nil } }) do
    check(B.beltOfSeat(t[1], t[2], t[3]) == t[4], t[1] .. " " .. t[2] .. ": " .. tostring(t[4]))
end
GAME.finish()
