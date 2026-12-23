require "RVFRoadworthy/Kinds"

-- Diesel as a fuel of its own. state.diesel = the share of diesel in the tank, nil while it holds what its engine burns
local R = RVFRoadworthy
local Fuel = {}
R.Fuel = Fuel

Fuel.DIESEL = "RVFDiesel"
Fuel.SHOWS = 0.02
Fuel.STARTS_BELOW = 0.7
Fuel.PLUGS_FOUL_IN = 10
Fuel.WEARS_A_MINUTE = 0.5
Fuel.LOSES = { power = 0.7, stallsFrom = 0.3 }

local OTHER = { petrol = "diesel", diesel = "petrol" }

function Fuel.other(fuel)
    return OTHER[fuel]
end

function Fuel.burnt(kind)
    return R.KINDS[kind].diesel and "diesel" or R.KINDS[kind].petrol and "petrol" or nil
end

-- What this vehicle burns; nil for anything without an engine of ours
function Fuel.of(vehicle)
    local kind = R.enginesOurs() and R.kindOf(vehicle)
    return kind and Fuel.burnt(kind) or nil
end

function Fuel.dieselShare(state)
    return state.diesel or (Fuel.burnt(state.kind) == "diesel" and 1 or 0)
end

function Fuel.wrong(state)
    if not state.diesel then return 0 end
    return Fuel.burnt(state.kind) == "diesel" and 1 - state.diesel or state.diesel
end

function Fuel.holds(state, share)
    state.diesel = share
    if Fuel.wrong(state) < Fuel.SHOWS then state.diesel = nil end
end

function Fuel.pour(state, before, litres, share)
    if litres <= 0 then return end
    before = math.max(0, before)
    Fuel.holds(state, (Fuel.dieselShare(state) * before + share * litres) / (before + litres))
end

function Fuel.running(state, minutes)
    local wrong = Fuel.wrong(state)
    if wrong <= 0 then return end
    if R.KINDS[state.kind].diesel then
        state.engineWear = (state.engineWear or 0) + minutes * wrong * Fuel.WEARS_A_MINUTE
        state.spoiltFilter = true
    else
        state.fouling = (state.fouling or 0) + minutes * wrong / Fuel.PLUGS_FOUL_IN
        if state.fouling >= 1 then state.fouled, state.fouling = true, nil end
    end
end

function Fuel.power(state)
    return 1 - Fuel.LOSES.power * Fuel.wrong(state)
end

function Fuel.dead(state)
    return Fuel.wrong(state) >= Fuel.STARTS_BELOW
end

function Fuel.starves(state)
    return math.max(0, Fuel.wrong(state) - Fuel.LOSES.stallsFrom)
end

function Fuel.drained(state)
    state.airInFuel = R.KINDS[state.kind].diesel or nil
    state.diesel = nil
end

-- Cans and pumps

function Fuel.fluid(fuel)
    return fuel == "diesel" and Fluid.Get(Fuel.DIESEL) or Fluid.Petrol
end

function Fuel.held(container)
    return container:getSpecificFluidAmount(Fuel.fluid("petrol")), container:getSpecificFluidAmount(Fuel.fluid("diesel"))
end

function Fuel.inside(container)
    local petrol, diesel = Fuel.held(container)
    return petrol + diesel > 0 and diesel / (petrol + diesel) or 0
end

function Fuel.fill(container, petrol, diesel)
    container:Empty()
    if petrol > 0 then container:addFluid(Fuel.fluid("petrol"), petrol) end
    if diesel > 0 then container:addFluid(Fuel.fluid("diesel"), diesel) end
end

function Fuel.pumpOf(object)
    return R.enginesOurs() and object:hasModData() and object:getModData().RVFuel == "diesel" and "diesel" or "petrol"
end

-- The game knows one fuel. While its own code runs through here, that one is the fuel asked for, and its texts say so
local TEXTS = {
    ContextMenu_VehicleAddGas = "IGUI_RVFRoadworthy_AddDiesel",
    ContextMenu_VehicleSiphonGas = "IGUI_RVFRoadworthy_SiphonDiesel",
    ContextMenu_VehicleRefuelFromPump = "IGUI_RVFRoadworthy_RefuelDiesel",
    ContextMenu_TakeGasFromPump = "IGUI_RVFRoadworthy_TakeDiesel",
}

local gameFluid, gameText
local asDiesel = setmetatable({}, { __index = function(_, key)
    if key == "Petrol" then return gameFluid.Get(Fuel.DIESEL) end
    return gameFluid[key]
end })

local function dieselText(key, ...)
    return gameText(TEXTS[key] or key, ...)
end

function Fuel.as(fuel, work, ...)
    if fuel ~= "diesel" or Fuel.now == "diesel" then return work(...) end
    local before = Fuel.now
    gameFluid, gameText = Fluid, getText
    Fuel.now, Fluid, getText = "diesel", asDiesel, dieselText
    local ok, result = pcall(work, ...)
    Fuel.now, Fluid, getText = before, gameFluid, gameText
    if not ok then error(result) end
    return result
end
