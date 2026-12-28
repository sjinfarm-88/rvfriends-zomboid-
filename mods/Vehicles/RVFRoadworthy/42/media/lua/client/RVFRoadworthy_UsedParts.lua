require "ISUI/ISToolTipInv"
require "RVFRoadworthy_Rig"

local R = RVFRW
local render = ISToolTipInv.render

local function describe(item)
    local worn = item and R.Salvage.partOf(item:getFullType()) and R.Salvage.wear(item)
    if not worn then return end
    item:setTooltip(getText("Tooltip_RVFRoadworthy_Used", (R.Rig.used(R.Salvage.partOf(item:getFullType()), worn, getSpecificPlayer(0)))))
end

function ISToolTipInv:render()
    describe(self.item)
    return render(self)
end
