require "RVFUI/Core"

local UI = RVFUI
if UI.RealisticTemperature then return end

local RT = { MOD = "RC_RealisticColdMod" }
UI.RealisticTemperature = RT

function RT.active()
    local mods = getActivatedMods()
    return mods ~= nil and mods:contains(RT.MOD)
end

function RT.api()
    local sim = RC_TempSim
    if type(sim) ~= "table" or type(sim.getTemperaturePanelData) ~= "function" or type(sim.clothingCoolingMultiplier) ~= "function" then
        return nil
    end
    return sim
end

local function number(v)
    return type(v) == "number" and v or nil
end

function RT.read(player)
    local sim = RT.api()
    if not sim then return nil end
    local panel = sim.getTemperaturePanelData(player)
    local air = panel and number(panel.airC)
    if not air then return nil end
    local cooling = number((sim.clothingCoolingMultiplier(player, air)))
    if not cooling then return nil end
    local out = {
        air = air,
        cooling = cooling,
        bias = number(sim.INSULATION_COLD_SPREAD_BIAS),
        wetCooling = number(sim.BODY_WETNESS_COLD_COOLING_MULT),
        damageStage = number(sim.HYPOTHERMIA_DAMAGE_STAGE_THRESHOLD),
    }
    local perTick, every = number(sim.HYPOTHERMIA_DAMAGE_PER_TICK), number(sim.HYPOTHERMIA_DAMAGE_INTERVAL_MIN)
    if perTick and every and every > 0 then out.damagePerMinute = perTick / every end
    return out
end

return RT
