require("ISUI/ISToolTipInv")

local LINE_LENGTH = 60

-- The game writes every gun a part fits on one line, which would run off the screen.
local function gunNames(part)
    local lines, line = {}, ""
    local guns = part:getMountOn()
    for i = 0, guns:size() - 1 do
        local name = getItemNameFromFullType(guns:get(i)) .. (i < guns:size() - 1 and ", " or "")
        if line ~= "" and #line + #name > LINE_LENGTH then
            table.insert(lines, line)
            line = ""
        end
        line = line .. name
    end
    table.insert(lines, line)
    return table.concat(lines, "\n")
end

local function copyOf(list)
    local copy = ArrayList.new()
    for i = 0, list:size() - 1 do copy:add(list:get(i)) end
    return copy
end

local render = ISToolTipInv.render
function ISToolTipInv:render()
    local part = self.item
    if not instanceof(part, "WeaponPart") or part:getMountOn():size() < 2 then return render(self) end
    local guns, tooltip, saved = copyOf(part:getMountOn()), part:getTooltip(), part:getModData().Tooltip
    local text = tooltip and "\n" .. getText(tooltip) or ""
    part:setTooltip((gunNames(part) .. text):gsub("%%", "%%%%"))
    part:setMountOn(ArrayList.new())
    render(self)
    part:setMountOn(guns)
    part:setTooltip(tooltip)
    part:getModData().Tooltip = saved
end
