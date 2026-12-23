require "TimedActions/ISTakeFuel"
require "Vehicles/TimedActions/ISRefuelFromGasPump"
require "Vehicles/TimedActions/ISAddGasolineToVehicle"
require "Vehicles/TimedActions/ISTakeGasolineFromVehicle"
require "RVFRoadworthy/State"

-- The game moves the litres. This keeps count of which fuel they were
local R = RVFRoadworthy
local Fuel, State = R.Fuel, R.State

local function after(action, names, work)
    for _, name in ipairs(names) do
        local game = action[name]
        if game then
            action[name] = function(self, ...)
                local result = game(self, ...)
                if not isClient() and self.vehicle and self.part and Fuel.of(self.vehicle) then work(self) end
                return result
            end
        end
    end
end

local function whenAsked(action, look)
    local game = action.getDuration
    function action:getDuration(...)
        local units = game(self, ...)
        if self.vehicle and self.part and R.enginesOurs() then look(self) end
        return units
    end
end

local function poured(self)
    local state = State.of(self.vehicle)
    if not state or self.counted then return end
    self.counted = true
    local litres = self.part:getContainerContentAmount() - self.tankStart
    Fuel.pour(state, self.tankStart, litres, self.dieselShare or 0)
    R.Server.changed(self.vehicle)
end

local ENDS = { "complete", "serverStop", "stop" }

whenAsked(ISRefuelFromGasPump, function(self) self.dieselShare = Fuel.pumpOf(self.fuelStation) == "diesel" and 1 or 0 end)
after(ISRefuelFromGasPump, ENDS, poured)

whenAsked(ISAddGasolineToVehicle, function(self) self.dieselShare = self.fluidCont and Fuel.inside(self.fluidCont) end)
after(ISAddGasolineToVehicle, ENDS, poured)

whenAsked(ISTakeGasolineFromVehicle, function(self)
    if not self.fluidCont then return end
    self.canPetrol, self.canDiesel = Fuel.held(self.fluidCont)
    self.canOther = self.fluidCont:getAmount() - self.canPetrol - self.canDiesel
end)

-- The game fills every can with gasoline, or with more of what it held
after(ISTakeGasolineFromVehicle, { "update", "complete", "serverStop", "stop" }, function(self)
    local state = State.of(self.vehicle)
    local share = state and Fuel.dieselShare(state) or 0
    if share + self.canDiesel <= 0 or self.canOther > 0.01 then return end
    local taken = self.fluidCont:getAmount() - self.canPetrol - self.canDiesel
    if taken <= 0 then return end
    Fuel.fill(self.fluidCont, self.canPetrol + taken * (1 - share), self.canDiesel + taken * share)
    self.item:syncItemFields()
end)

for _, name in ipairs({ "updateUse", "complete" }) do
    local game = ISTakeFuel[name]
    ISTakeFuel[name] = function(self, ...)
        return Fuel.as(Fuel.pumpOf(self.fuelStation), game, self, ...)
    end
end
