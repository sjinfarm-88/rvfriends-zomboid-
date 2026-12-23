require "RVFHandheld/Look"

local H = RVFHandheld
local Look = H.Look
if H.Float then return end

local Float = {}
H.Float = Float

local SIZES = { small = { 0.8, -1 }, normal = { 1, 0 }, large = { 1.25, 1 } }
local IDLE_MS, IDLE_ALPHA, SAVE_DELAY_MS = 8000, 0.35, 1000
local ALPHA_AT = { drawRect = 5, drawRectBorder = 5, drawTextureScaled = 6, drawText = 7, drawTextRight = 7 }

function Float.readValues(file)
    local reader, values = getModStorage():reader(file), {}
    local line = reader and reader:readLine()
    while line do
        local key, value = tostring(line):match("^(%w+)=(.*)$")
        if key then values[key] = value end
        line = reader:readLine()
    end
    if reader then reader:close() end
    return values
end

function Float.writeValues(file, values)
    local writer = getModStorage():writer(file)
    if not writer then return end
    for key, value in pairs(values) do writer:writeln(key .. "=" .. tostring(value)) end
    writer:close()
end

function Float.clampToScreen(panel, x, y)
    local w, h = Look.screen()
    return H.clamp(x, 0, math.max(0, w - panel.width)), H.clamp(y, 0, math.max(0, h - panel.height))
end

function Float.grab(panel, x, y)
    panel.moving = { x = x, y = y }
    panel:setCapture(true)
end

function Float.drag(panel)
    if not panel.moving then return false end
    local x, y = Float.clampToScreen(panel, getMouseX() - panel.moving.x, getMouseY() - panel.moving.y)
    panel:setX(x)
    panel:setY(y)
    return true
end

function Float.drop(panel)
    if not panel.moving then return false end
    panel.moving = nil
    panel:setCapture(false)
    return true
end

function Float.size(settings, length)
    return math.floor(length * Look.scale() * (SIZES[settings.size] or SIZES.normal)[1] + 0.5)
end

function Float.font(settings)
    return Look.font((SIZES[settings.size] or SIZES.normal)[2])
end

function Float.isSize(name)
    return SIZES[name] ~= nil
end

local savesDue = {}

function Float.saveSoon(save)
    savesDue[save] = getTimestampMs() + SAVE_DELAY_MS
end

Events.OnTick.Add(function()
    for save, at in pairs(savesDue) do
        if getTimestampMs() >= at then
            savesDue[save] = nil
            save()
        end
    end
end)

-- A panel whose content stays the same and that nobody points at fades to a third, if its settings ask for it
function Float.fade(panel, settings, content, now)
    if panel.content ~= content or panel:isMouseOver() or panel.moving then panel.content, panel.lastChange = content, now end
    local hud = RVFUI and RVFUI.options and RVFUI.options.hudOpacity or 100
    local target = settings.opacity / 100 * hud / 100
    if settings.fade and now - panel.lastChange > IDLE_MS then target = target * IDLE_ALPHA end
    local alpha = panel.fadeAlpha or target
    alpha = alpha + (target - alpha) * 0.15
    panel.fadeAlpha = math.abs(alpha - target) < 0.01 and target or alpha
end

function Float.fadeable(Panel)
    for name, at in pairs(ALPHA_AT) do
        local draw = Panel[name]
        Panel[name] = function(self, ...)
            local args = { ... }
            args[at] = (args[at] or 1) * (self.fadeAlpha or 1)
            return draw(self, unpack(args, 1, math.max(select("#", ...), at)))
        end
    end
end
