-- Interface: Plus takes two buttons off the Vehicle tab that Vehicle Tuning Compatibility still wants to place,
-- so the tab errored and "Tuning / Armor" never got a place. It now sits beside Storage.
local mods = getActivatedMods()
if not mods:contains("ViewpointUI_InventoryPlus") or not mods:contains("ViewpointVehicleTuningCompat") then return end
require "ViewpointUI_VehicleMechanics"
require "ViewpointVehicleTuningCompat"

local Vehicle = ViewpointUI and ViewpointUI.Screens and ViewpointUI.Screens.Vehicle
if not Vehicle or not Vehicle.tuningCompatInstalled then return end
local Theme = ViewpointUI.UI.Theme

local noButton = { layout = function() end }
local removed = { __index = { sit = noButton, mechanics = noButton } }

local layout = Vehicle.layout
function Vehicle:layout(x, y, w, h)
    setmetatable(self.buttons, removed)
    layout(self, x, y, w, h)
    local width, gap = Theme.px(140), Theme.px(10)
    local height = Theme.fontHeight(Theme.font()) + gap
    self.buttons.storage:layout(x + w - width, y, width, height)
    self.buttons.tuningArmor:layout(x + w - width * 2 - gap, y, width, height)
end
