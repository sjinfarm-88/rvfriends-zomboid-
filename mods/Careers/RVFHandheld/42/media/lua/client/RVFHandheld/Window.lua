require "RVFHandheld/Device"
require "RVFHandheld/Float"

local H = RVFHandheld
local Look, Float = H.Look, H.Float
if H.Window then return end

local SHARE_W, SHARE_H = 0.90, 0.90
local LEAST_W, LEAST_H, EDGE = 1180, 700, 20

local Window = H.Device:derive("RVFHandheldWindow")
H.Window = Window

function Window:new(player)
    local sw, sh = Look.screen()
    local w = math.min(sw - EDGE * 2, math.max(LEAST_W, math.floor(sw * SHARE_W)))
    local h = math.min(sh - EDGE * 2, math.max(LEAST_H, math.floor(sh * SHARE_H)))
    local o = H.Device.new(self, math.floor((sw - w) / 2), math.floor((sh - h) / 2), w, h, player)
    -- Viewpoint frees the mouse for the game's own windows, which it knows by this name; its Interface looks for moveWithMouse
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

function Window:onMouseDown(x, y)
    self:bringToTop()
    if not self:press(x, y) and not self:isOnGlass(x, y) then Float.grab(self, x, y) end
    return true
end

function Window:onMouseMove()
    return Float.drag(self)
end
Window.onMouseMoveOutside = Window.onMouseMove

function Window:onMouseUp()
    Float.drop(self)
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
