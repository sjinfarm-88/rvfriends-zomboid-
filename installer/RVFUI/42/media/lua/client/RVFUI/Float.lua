require "RVFUI/Core"

local UI = RVFUI
if UI.Float then return end

local Float = {}
UI.Float = Float

function Float.readLines(file)
    local ok, reader = pcall(getFileReader, file, false)
    if not ok or not reader then return nil end
    local lines = {}
    local line = reader:readLine()
    while line do
        lines[#lines + 1] = line
        line = reader:readLine()
    end
    reader:close()
    return lines
end

function Float.writeLines(file, lines)
    local ok, writer = pcall(getFileWriter, file, true, false)
    if not ok or not writer then return end
    for _, line in ipairs(lines) do writer:writeln(line) end
    writer:close()
end

function Float.pairsOf(lines)
    local out = {}
    for _, line in ipairs(lines or {}) do
        local k, v = tostring(line):match("^(%w+)=(.*)$")
        if k then out[k] = v end
    end
    return out
end

function Float.clampToScreen(el, x, y)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    return math.max(0, math.min(sw - el.width, x)), math.max(0, math.min(sh - el.height, y))
end

function Float.movable(Panel, onDropped, settings)
    function Panel:onMouseDown(x, y)
        if self.canMove and not self:canMove() then return false end
        if settings and settings().locked then return true end
        self.moving = { dx = x, dy = y }
        if self.setCapture then self:setCapture(true) end
        return true
    end

    function Panel:onMouseMove()
        if not self.moving then return false end
        local x, y = Float.clampToScreen(self, getMouseX() - self.moving.dx, getMouseY() - self.moving.dy)
        self:setX(x)
        self:setY(y)
        return true
    end
    Panel.onMouseMoveOutside = Panel.onMouseMove

    function Panel:onMouseUp()
        if not self.moving then return false end
        self.moving = nil
        if self.setCapture then self:setCapture(false) end
        onDropped(self, self:getX(), self:getY())
        return true
    end
    Panel.onMouseUpOutside = Panel.onMouseUp
end

function Float.lockOption(menu, s, save)
    menu:addOption(Float.toggleLabel(s.locked, "Lock in place"), nil, function()
        s.locked = not s.locked
        save()
    end)
end

function Float.toggleLabel(on, name)
    return (on and "[x] " or "[  ] ") .. name
end

return Float
