require "ISUI/ISToolTip"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
if UI.Float then return end

local Float = {}
UI.Float = Float

local function storage()
    if type(getModStorage) ~= "function" then return nil end
    local ok, store = pcall(getModStorage)
    return ok and store or nil
end

local function openReader(file)
    local store = storage()
    return store and store:reader(file) or nil
end

local function openWriter(file)
    local store = storage()
    return store and store:writer(file) or nil
end

function Float.readLines(file)
    local reader = openReader(file)
    if not reader then return nil end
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
    local writer = openWriter(file)
    if not writer then return end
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

function Float.tip(text)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip.description = text
    return tip
end

Float.SIZES = { small = { 0.8, -1 }, normal = { 1, 0 }, large = { 1.25, 1 } }
Float.SIZE_ORDER = { "small", "normal", "large" }
Float.SIZE_NAMES = { small = "Small", normal = "Normal", large = "Large" }
local IDLE_MS = 8000
local IDLE_ALPHA = 0.35

function Float.lookDefaults(s, fade)
    s.opacity, s.size, s.fade = 100, "normal", fade == true
    return s
end

function Float.encodeLook(s, lines)
    lines[#lines + 1] = "opacity=" .. math.floor(s.opacity or 100)
    lines[#lines + 1] = "size=" .. (s.size or "normal")
    lines[#lines + 1] = "fade=" .. (s.fade and "1" or "0")
    return lines
end

function Float.decodeLook(kv, s)
    local o = tonumber(kv.opacity)
    if o then s.opacity = math.max(20, math.min(100, o)) end
    if Float.SIZES[kv.size or ""] then s.size = kv.size end
    if kv.fade then s.fade = kv.fade == "1" end
    return s
end

function Float.sizeScale(s) return (Float.SIZES[s.size] or Float.SIZES.normal)[1] end

function Float.fontFor(s, shift)
    return Theme.fontShift((Float.SIZES[s.size] or Float.SIZES.normal)[2] + (shift or 0))
end

function Float.sizer(settings)
    return function(v) return math.floor(v * Theme.scale() * Float.sizeScale(settings()) + 0.5) end
end

function Float.lookRows(settings, save, fadeTip)
    local function bind(row, key)
        row.get = function() return settings()[key] end
        row.set = function(v) settings()[key] = v; save() end
        return row
    end
    local sizes = {}
    for _, id in ipairs(Float.SIZE_ORDER) do sizes[#sizes + 1] = { id, Float.SIZE_NAMES[id] } end
    return {
        bind({ kind = "choice", label = "Size", tip = "On top of the RVF UI text size in Mod Options.", choices = sizes }, "size"),
        bind({ kind = "slider", label = "Opacity", min = 20, max = 100, step = 5, show = function(v) return math.floor(v) .. "%" end }, "opacity"),
        bind({ kind = "tick", label = "Fade when nothing changes", tip = fadeTip }, "fade"),
        bind({ kind = "tick", label = "Lock in place", tip = "No dragging. The gear and right-click still work." }, "locked"),
    }
end

local SAVE_DELAY_MS = 1000
local pendingSaves = {}

function Float.saveSoon(save)
    pendingSaves[save] = getTimestampMs() + SAVE_DELAY_MS
end

function Float.saveDue(now)
    for save, at in pairs(pendingSaves) do
        if not now or now >= at then
            pendingSaves[save] = nil
            save()
        end
    end
end

Events.OnTick.Add(function() Float.saveDue(getTimestampMs()) end)

Float.GEAR = "media/ui/inventoryPanes/Button_Settings.png"

function Float.inGear(g, x, y)
    local dx, dy = x - g.cx, y - g.cy
    return dx * dx + dy * dy <= (g.r + 2) * (g.r + 2)
end

function Float.drawGear(ui, g, hot)
    local disc, gear, glass = Theme.texture(Theme.tex.disc), Theme.texture(Float.GEAR), Theme.color.glass
    local cx, cy, r = g.cx, g.cy, g.r
    if disc then
        ui:drawTextureScaled(disc, cx - r, cy - r, r * 2, r * 2, hot and 0.55 or 0.3, 1, 1, 1)
        ui:drawTextureScaled(disc, cx - r + 1, cy - r + 1, r * 2 - 2, r * 2 - 2, 0.95, glass.r, glass.g, glass.b)
    else
        ui:drawRect(cx - r, cy - r, r * 2, r * 2, 0.95, glass.r, glass.g, glass.b)
    end
    if gear then ui:drawTextureScaled(gear, cx - r * 0.65, cy - r * 0.65, r * 1.3, r * 1.3, hot and 1 or 0.8, 1, 1, 1) end
    if not hot then return end
    local font = ui.rvfFont or Theme.font()
    local text = "Settings"
    local tw, th = Theme.textWidth(text, font), Theme.fontHeight(font)
    local left = ui:getAbsoluteX() + cx > getCore():getScreenWidth() / 2
    local x, y = left and (cx - r - 6 - tw) or (cx + r + 6), cy - th / 2
    ui:drawRect(x - 4, y - 1, tw + 8, th + 2, 0.85, glass.r, glass.g, glass.b)
    Theme.text(ui, text, x, y, Theme.color.text)
end

function Float.noteContent(panel, signature, now)
    if panel.lookSignature ~= signature then
        panel.lookSignature = signature
        panel.lastChange = now
    end
end

function Float.updateFade(panel, s, now)
    if panel.isMouseOver and panel:isMouseOver() then panel.lastChange = now end
    local base = (s.opacity or 100) / 100 * ((UI.options and UI.options.hudOpacity or 100) / 100)
    local target = base
    panel.baseAlpha = base
    if s.fade and panel.moving == nil and now - (panel.lastChange or now) > IDLE_MS then target = base * IDLE_ALPHA end
    local current = panel.fadeAlpha or target
    panel.fadeAlpha = current + (target - current) * 0.15
    if math.abs(panel.fadeAlpha - target) < 0.01 then panel.fadeAlpha = target end
    panel.rvfFont = Float.fontFor(s)
end

local ALPHA_ARG = { drawRect = 5, drawRectBorder = 5, drawTexture = 4, drawTextureScaled = 6, drawTextureScaledAspect = 6, drawTextureScaledUniform = 5,
    drawText = 7, drawTextRight = 7, drawTextCentre = 7 }

function Float.fadeable(Panel)
    for name, at in pairs(ALPHA_ARG) do
        local base = Panel[name]
        if base then
            Panel[name] = function(self, ...)
                local f = self.fadeAlpha
                if not f or f >= 1 then return base(self, ...) end
                local args = { ... }
                local n = math.max(select("#", ...), at)
                args[at] = (args[at] or 1) * f
                return base(self, unpack(args, 1, n))
            end
        end
    end
end

return Float
