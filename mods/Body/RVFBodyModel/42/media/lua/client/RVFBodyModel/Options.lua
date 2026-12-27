local SWINGS = { "off", "calm", "natural", "lively" }
local STANDARD = 2

local function applySwing()
    local api = PZAPI and PZAPI.ModOptions
    local options = api and api:getOptions("RVFBodyModel")
    local swing = options and options:getOption("swing")
    if not swing or not swing.getValue or not RVFBodyModel_swing then return end
    RVFBodyModel_swing(SWINGS[tonumber(swing:getValue())] or SWINGS[STANDARD])
end

if PZAPI and PZAPI.ModOptions then
    local options = PZAPI.ModOptions:create("RVFBodyModel", "RVF Body Model")
    local swing = options:addComboBox("swing", getText("UI_RVFBodyModel_Swing"), getText("UI_RVFBodyModel_Swing_tooltip"))
    for i, word in ipairs(SWINGS) do swing:addItem(getText("UI_RVFBodyModel_Swing_" .. word), i == STANDARD) end
    options.apply = applySwing
end

Events.OnMainMenuEnter.Add(applySwing)
Events.OnGameStart.Add(applySwing)
