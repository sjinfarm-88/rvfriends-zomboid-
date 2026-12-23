local G = dofile("tools/lua-tests/game.lua")

local drawn, words, quads, toggled = {}, {}, 0, 0
function require() end
function getTexture(name) return name end
function getText(key) return key end
local ms = 0
function getTimestampMs() return ms end
ISUIHandler = { allUIVisible = true }
UIFont = {}
ISUIElement = {}
function ISUIElement:derive() return setmetatable({}, { __index = self }) end
function ISUIElement.new(class, x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, { __index = class }) end
function ISUIElement:initialise() end
function ISUIElement:instantiate() self.javaObject = { DrawTexture = function() quads = quads + 1 end } end
function ISUIElement:addToUIManager() self.up = true end
function ISUIElement:removeFromUIManager() self.up = false end
function ISUIElement:getAbsoluteX() return self.x end
function ISUIElement:getAbsoluteY() return self.y end
function ISUIElement:setX(v) self.x = v end
function ISUIElement:setY(v) self.y = v end
function ISUIElement:setWidth(v) self.width = v end
function ISUIElement:setHeight(v) self.height = v end
function ISUIElement:drawTextureScaled(name) drawn[name:match("rvfr_([%w_]+)%.png$")] = true end
function ISUIElement:drawTextCentre(text) words[text:match("_(%w+)$")] = true end

local driver, car = {}, {}
function car:isDriver(player) return player == driver end
function car:isEngineRunning() return car.runs == true end
function driver:getVehicle() return driver.sits and car end
function getSpecificPlayer() return driver end
local dashboard = { w = 1090 }
function dashboard:getIsVisible() return true end
function dashboard:getWidth() return self.w end
function dashboard:getHeight() return 212 * self.w / 1090 end
function dashboard:getX() return (2560 - self.w) / 2 end
function dashboard:getY() return 1440 - self:getHeight() end
function getPlayerVehicleDashboard() return dashboard end

local snap = { kind = "semi", front = 120, rear = 110, trailer = 100, parked = false, lowAir = false }
RVFRoadworthy = {
    KINDS = { semi = { brakes = "spring" }, armytruck = { brakes = "assisted" }, motorhome = { brakes = "hydraulic" } },
    Client = { of = function() return snap end },
    Menu = { togglePark = function() toggled = toggled + 1 end },
}
dofile("mods/Vehicles/RVFRoadworthy/42/media/lua/client/RVFRoadworthy_Gauges.lua")
local Pod = RVFRoadworthyPod
local pod
local new = Pod.new
function Pod:new() pod = new(self) return pod end

local function draw(seconds)
    ms = ms + seconds * 1000
    drawn, words, quads = {}, {}, 0
    G.fire("OnPreUIDraw")
    if pod and pod.up then pod:render() end
end

draw(0)
G.same(pod, nil, "no gauge on foot")
driver.sits, dashboard.vehicle = true, car
draw(0)
G.check(pod.up and drawn.housing and quads == 2, "the driver of a semi has a gauge with two needles")
G.check(drawn.park_in and drawn.trailer_in and words.Released and words.Supplied and not drawn.low_air, "both knobs are in while driving")
G.check(pod.x > dashboard:getX() + dashboard.w and pod.y + pod.height == 1440, "it stands beside the dashboard, at the bottom of the screen")

snap = { kind = "semi", front = 46, rear = 28, trailer = 18, parked = true, lowAir = true }
draw(0.1)
G.check(pod.front > 46 and pod.front < 120, "the needle swings, it doesn't jump")
draw(5)
G.check(math.abs(pod.front - 46) < 0.1, "and ends at the pressure")
G.check(drawn.low_air and drawn.park_out and drawn.trailer_out and words.Set and words.NoAir, "with low air the lamp is lit and both knobs are out")

G.check(pod:onMouseDown(287, 96) and toggled == 1, "a click on the yellow knob works the parking brake")
G.check(not pod:onMouseDown(100, 200) and toggled == 1, "a click beside it does nothing")

dashboard.w = 545
draw(0.1)
G.check(pod.width == 190 and not words.Set, "it shrinks with the dashboard, without words when they would not fit")
snap = { kind = "armytruck", front = 100, rear = 100, parked = false, lowAir = false }
draw(0.1)
G.check(drawn.housing_small and not drawn.park_in, "an army truck has the gauge without the knobs")
snap = { kind = "motorhome" }
draw(0.1)
G.same(pod.up, false, "no gauge without air brakes")

snap = { kind = "semi", front = 120, rear = 120, parked = false, lowAir = false, lamps = { water = true, check = false, stop = false } }
dashboard.w = 1090
draw(0.1)
G.check(drawn.lamps and drawn.lamp_water and not drawn.lamp_check and not drawn.lamp_stop, "a diesel has a lamp strip, lit where something is wrong")
car.runs = true
draw(1)
G.check(drawn.lamp_check and drawn.lamp_stop, "starting the engine lights all of them for a moment")
draw(3)
G.check(drawn.lamp_water and not drawn.lamp_check and not drawn.lamp_stop, "and then only what is wrong stays lit")
snap = { kind = "armytruck", front = 100, rear = 100, parked = false, lowAir = false, lamps = { water = false, check = false, stop = true } }
draw(0.1)
G.check(drawn.lamps_small and drawn.lamp_stop_small and not drawn.lamps, "the small gauge has the small strip")
snap.lamps = nil
draw(0.1)
G.same(drawn.lamps_small, nil, "no lamps where another mod has the engine")

snap = { kind = "motorhome", lamps = { oil = true, temp = false, check = false } }
draw(0.1)
G.check(pod.up and drawn.lamps_petrol_small and drawn.lamp_oil_small and not drawn.lamp_temp_small and not drawn.lamp_check_small,
    "a petrol engine has its own lamps: oil, temperature, check engine")
G.check(not drawn.dial and not drawn.housing_small and quads == 0 and pod.height == 75 and pod.y + pod.height == 1440, "and no air gauge, just the strip")
G.check(not pod:onMouseDown(100, 30), "a click on the strip does nothing")
car.runs = false
draw(0.1)
snap.lamps, car.runs = { oil = false, temp = false }, true
draw(0.1)
G.check(drawn.lamp_oil_small and drawn.lamp_temp_small and not drawn.lamp_check_small, "a car without a computer has no check engine light to prove")
snap = { kind = "semi", front = 120, rear = 110, parked = false, lowAir = false }
draw(0.1)
G.check(drawn.dial and pod.height == 270, "back in a semi the gauge is back")
G.finish()
