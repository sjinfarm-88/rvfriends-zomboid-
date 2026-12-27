require "RVFHandheld/Device"
require "RVFHandheld/Float"

local H = RVFHandheld
local Look, Float, Machine, Rack, Device = H.Look, H.Float, H.Machine, H.Rack, H.Device
if H.Window then return end

local SHARES = { large = 1, middle = 0.85, small = 0.7 }
local LEAST_SCALE = 0.6

local Window = Device:derive("RVFHandheldWindow")
H.Window = Window

function Window:new(player)
    local o = Device.new(self, 0, 0, 100, 100, player)
    o.Type = "ISLiteratureUI"
    o.moveWithMouse = true
    o:setWantKeyEvents(true)
    o.onClose = Window.close
    o.controls = {
        addControl = function(control) o:addChild(control) end,
        placeControl = function(control, x, y, width, height)
            control:setX(x)
            control:setY(y)
            control:setWidth(width)
            control:setHeight(height)
        end,
    }
    return o
end

function Window:fit()
    local sw, sh = Look.screen()
    local wanted = Machine.now.size .. sw .. "x" .. sh
    if self.fitted == wanted then return end
    self.fitted = wanted
    local whole = math.min(sw / H.RACK.width, sh / H.RACK.height)
    local scale = math.min(whole, math.max(LEAST_SCALE, whole * SHARES[Machine.now.size]))
    local w, h = math.floor(H.RACK.width * scale + 0.5), math.floor(H.RACK.height * scale + 0.5)
    self:setWidth(w)
    self:setHeight(h)
    self:setX(math.floor((sw - w) / 2))
    self:setY(math.floor((sh - h) / 2))
end

function Window:prerender()
    self:fit()
    Device.prerender(self)
end

function Window:onMouseDown(x, y)
    self:bringToTop()
    if not self:press(x, y) and Rack.isOnCase(self, x, y) then Float.grab(self, x, y) end
    return true
end

function Window:onMouseMove()
    return Float.drag(self) or self:turnWithMouse()
end
Window.onMouseMoveOutside = Window.onMouseMove

function Window:onMouseUp()
    Float.drop(self)
    self:release()
    return true
end
Window.onMouseUpOutside = Window.onMouseUp

function Window:onRightMouseDown() return true end
function Window:onRightMouseUp() return true end

function Window:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

function Window:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then Window.close() end
end

function Window.isOpen()
    return Window.shown ~= nil and Window.shown:getIsVisible()
end

function Window.open(page)
    local player = H.player()
    if not player then return end
    if not Window.shown then
        Window.shown = Window:new(player)
        Window.shown:initialise()
        Window.shown:instantiate()
        Window.shown:addToUIManager()
    end
    Window.shown:setVisible(true)
    Window.shown:bringToTop()
    Window.shown:fit()
    Window.shown:onShow({ page = page })
end

function Window.close()
    if not Window.isOpen() then return end
    Float.drop(Window.shown)
    Window.shown:onHide()
    Window.shown:setVisible(false)
end

Events.OnPlayerDeath.Add(function()
    if not Window.shown then return end
    Window.close()
    Window.shown:removeFromUIManager()
    Window.shown = nil
end)
