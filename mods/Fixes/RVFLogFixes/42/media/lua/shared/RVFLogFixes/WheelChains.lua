-- The 1970 Freightliner COE names the wheel chains without their module, which Tuning 2 reads as Base, so they could never be fitted.
local SHORT = "ATAProtectionWheelsChain"
local FULL = "ATA2__ATAProtectionWheelsChain"

local function rename(list)
    if type(list) == "table" and list[SHORT] ~= nil and list[FULL] == nil then
        list[FULL] = list[SHORT]
        list[SHORT] = nil
    end
end

local function fixStep(step)
    if type(step) == "table" then
        rename(step.use)
        rename(step.result)
    end
end

local function fixTuningTable()
    local manager = getScriptManager()
    if type(ATA2TuningTable) ~= "table" or manager:getItem("Base." .. SHORT) or not manager:getItem("ATA2." .. SHORT) then return end
    for _, car in pairs(ATA2TuningTable) do
        for _, part in pairs(type(car) == "table" and type(car.parts) == "table" and car.parts or {}) do
            for _, model in pairs(type(part) == "table" and part or {}) do
                if type(model) == "table" then
                    fixStep(model.install)
                    fixStep(model.uninstall)
                end
            end
        end
    end
end

fixTuningTable()
Events.OnInitGlobalModData.Add(fixTuningTable)
