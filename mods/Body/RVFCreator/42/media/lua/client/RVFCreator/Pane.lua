require "RVFCreator/Core"
require "RVFCreator/Draw"

local C = RVFCreator
local D = C.Draw
local col = C.color
local Pane = {}
C.Pane = Pane

local BAR = 6

function Pane.new(screen, id)
    local pane = { screen = screen, id = id, rows = {}, scroll = 0, search = "", total = 0, x = 0, y = 0, w = 0, h = 0 }
    return setmetatable(pane, { __index = Pane })
end

function Pane:place(x, y, w, h)
    self.x, self.y, self.w, self.h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
end

function Pane:inner()
    return self.w - BAR - D.px(8)
end

function Pane:open(build)
    self.build = build
    self.scroll = 0
    self:fill()
end

function Pane:fill()
    local rows = {}
    if self.build then
        local ok, made = pcall(self.build, self)
        if ok then
            rows = made
        else
            C.log(self.id .. " list failed: " .. tostring(made))
            rows = { C.Widgets.note(C.text("UI_RVFCreator_listFailed", "This list could not be shown. The reason is in the game's log."), col.bad) }
        end
    end
    self.rows = rows
    self:measure()
end

function Pane:measure()
    local total = 0
    for _, r in ipairs(self.rows) do
        if r.measure then r.h = r.measure(self:inner()) end
        total = total + (r.h or 0)
    end
    self.total = total
    self:clamp()
end

function Pane:most()
    return math.max(0, self.total - self.h)
end

function Pane:clamp()
    self.scroll = math.max(0, math.min(self:most(), self.scroll))
end

function Pane:wheel(del)
    self.scroll = self.scroll + del * D.px(64)
    self:clamp()
end

function Pane:has(mx, my)
    return D.inside(mx, my, self.x, self.y, self.w, self.h)
end

function Pane:targetAt(mx, my)
    if not self:has(mx, my) then return nil end
    local y = self.y - self.scroll
    for _, r in ipairs(self.rows) do
        if my >= y and my < y + r.h then return r.hit and r.hit(mx - self.x, my - y, self:inner()) or nil end
        y = y + r.h
    end
end

function Pane:thumb()
    if self.total <= self.h then return nil end
    local th = math.max(D.px(30), self.h * self.h / self.total)
    return self.x + self.w - BAR, self.y + (self.h - th) * (self.scroll / self:most()), BAR, th
end

function Pane:thumbAt(mx, my)
    local x, _, w = self:thumb()
    return x ~= nil and D.inside(mx, my, x - 4, self.y, w + 8, self.h)
end

function Pane:drag(from, dy)
    local _, _, _, th = self:thumb()
    if not th or self.h <= th then return end
    self.scroll = from + dy * self:most() / (self.h - th)
    self:clamp()
end

function Pane:draw(ui, hover)
    if self.h <= 0 then return end
    ui.clip = self
    ui:setStencilRect(self.x, self.y, self.w, self.h)
    local y = self.y - self.scroll
    for _, r in ipairs(self.rows) do
        if y + r.h >= self.y and y <= self.y + self.h then r.draw(ui, self.x, y, self:inner(), r.h, hover) end
        y = y + r.h
    end
    ui:clearStencilRect()
    local x, ty, w, th = self:thumb()
    if x then
        D.rect(ui, x, self.y, w, self.h, col.white, 0.06)
        D.rect(ui, x, ty, w, th, self.held and col.accent or col.white, self.held and 1 or 0.42)
    end
end

function Pane:rebuild()
    self.screen:rebuild()
end

function Pane:changed()
    self.screen:changed()
end

function Pane:flash(...)
    self.screen:flash(...)
end

function Pane:setCamera(name)
    self.screen:setCamera(name)
end

function Pane:syncNames()
    self.screen:syncNames()
end

function Pane:fullName()
    return self.screen:fullName()
end

function Pane:closeSaved()
    self.screen:showSaved(false)
end

return Pane
