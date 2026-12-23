require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
if UI.Scroll then return end

local Scroll = {}
UI.Scroll = Scroll
local C = UI.Theme.color

Scroll.WIDTH = 5
local MIN_THUMB = 24
local REACH = 3

function Scroll.thumb(bar)
    if not bar or bar.h <= 0 or bar.content <= bar.h then return nil end
    local th = math.min(bar.h, math.max(MIN_THUMB, math.floor(bar.h * bar.h / bar.content)))
    local ty = math.floor((bar.h - th) * math.max(0, math.min(1, bar.scroll / (bar.content - bar.h))))
    return ty, th
end

function Scroll.draw(ui, bar, held)
    local ty, th = Scroll.thumb(bar)
    if not ty then return end
    ui:drawRect(bar.x, bar.y, Scroll.WIDTH, bar.h, 0.5, C.row.r, C.row.g, C.row.b)
    local c = held and C.accent or C.dim
    ui:drawRect(bar.x, bar.y + ty, Scroll.WIDTH, th, 0.9, c.r, c.g, c.b)
end

local function scrollFor(bar, thumbTop, th)
    local span = bar.h - th
    if span <= 0 then return bar.scroll end
    return math.max(0, math.min(bar.content - bar.h, thumbTop / span * (bar.content - bar.h)))
end

function Scroll.press(bar, mx, my)
    local ty, th = Scroll.thumb(bar)
    if not ty or mx < bar.x - REACH or mx > bar.x + Scroll.WIDTH + REACH or my < bar.y or my > bar.y + bar.h then return nil end
    local scroll = bar.scroll
    if my < bar.y + ty or my > bar.y + ty + th then scroll = scrollFor(bar, my - bar.y - th / 2, th) end
    return { bar = bar, from = my, scroll = scroll }
end

function Scroll.drag(grab, my)
    local bar = grab.bar
    local _, th = Scroll.thumb(bar)
    if not th then return grab.scroll end
    local span = bar.h - th
    if span <= 0 then return grab.scroll end
    return math.max(0, math.min(bar.content - bar.h, grab.scroll + (my - grab.from) * (bar.content - bar.h) / span))
end

function Scroll.listPanel(Panel)
    local down, up, upOutside = Panel.onMouseDown, Panel.onMouseUp, Panel.onMouseUpOutside
    function Panel:onMouseDown(x, y)
        local grab = Scroll.press(self.bar, x, y)
        if grab then
            self.scroll, self.barGrab = grab.scroll, grab
            return true
        end
        return down(self, x, y)
    end
    function Panel:onMouseMove()
        if not self.barGrab then return false end
        self.scroll = Scroll.drag(self.barGrab, self:getMouseY())
        return true
    end
    Panel.onMouseMoveOutside = Panel.onMouseMove
    function Panel:onMouseUp(x, y)
        if self.barGrab then
            self.barGrab = nil
            return true
        end
        return up and up(self, x, y) or false
    end
    function Panel:onMouseUpOutside(x, y)
        if self.barGrab then
            self.barGrab = nil
            return true
        end
        return upOutside and upOutside(self, x, y) or false
    end
end

return Scroll
