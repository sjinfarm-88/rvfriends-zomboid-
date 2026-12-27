require "ISUI/ISInventoryPane"
require "RVFBody/Content"

local B = RVFBody
local refresh = ISInventoryPane.refreshContainer

function ISInventoryPane:refreshContainer()
    refresh(self)
    for _, group in ipairs(self.itemslist) do
        if B.implants[group.items[1]:getFullType()] then
            for _, item in ipairs(group.items) do B.dress(item) end
        end
    end
end
