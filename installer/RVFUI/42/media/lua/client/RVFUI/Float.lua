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
    if store then
        local ok, reader = pcall(store.reader, store, file)
        if ok and reader then return reader end
    end
    local ok, reader = pcall(getFileReader, file, false)
    return ok and reader or nil
end

local function openWriter(file)
    local store = storage()
    if store then
        local ok, writer = pcall(store.writer, store, file)
        if ok and writer then return writer end
    end
    local ok, writer = pcall(getFileWriter, file, true, false)
    return ok and writer or nil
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

Float.OPACITY_STEPS = { 100, 85, 70, 55, 40 }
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

function Float.fontFor(s)
    return Theme.fontShift((Float.SIZES[s.size] or Float.SIZES.normal)[2])
end

function Float.sizer(settings)
    return function(v) return math.floor(v * Theme.scale() * Float.sizeScale(settings()) + 0.5) end
end

function Float.lookMenu(menu, s, save)
    local look = menu:getNew(menu)
    local opacity = look:getNew(look)
    for _, pct in ipairs(Float.OPACITY_STEPS) do
        opacity:addOption(pct .. "%" .. (s.opacity == pct and "  (on)" or ""), nil, function() s.opacity = pct; save() end)
    end
    look:addSubMenu(look:addOption("Opacity"), opacity)
    local size = look:getNew(look)
    for _, id in ipairs(Float.SIZE_ORDER) do
        size:addOption(Float.SIZE_NAMES[id] .. (s.size == id and "  (on)" or ""), nil, function() s.size = id; save() end)
    end
    look:addSubMenu(look:addOption("Size"), size)
    look:addOption(Float.toggleLabel(s.fade, "Fade when nothing changes"), nil, function() s.fade = not s.fade; save() end)
    menu:addSubMenu(menu:addOption("Look"), look)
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
