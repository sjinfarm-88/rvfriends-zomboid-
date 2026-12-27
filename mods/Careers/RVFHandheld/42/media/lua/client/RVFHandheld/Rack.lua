require "RVFHandheld/Look"
require "RVFHandheld/RackList"

local H = RVFHandheld
if H.Rack then return end

local Rack = {}
H.Rack = Rack

local LIST = H.RACK
local HOLD_MS = 130
local PARTS, LIGHT = "media/ui/RVFHandheld/rack-parts.png", "media/ui/RVFHandheld/rack-light.png"
local NEEDLE = "media/ui/RVFHandheld/rack-needle.png"
local KNOB_STOPS = 24
local KNOB_FROM, KNOB_TURN = -150, 300
local NEEDLE_FROM, NEEDLE_TURN = -50, 100
local textures = {}

Rack.KNOB_STOPS = KNOB_STOPS

local function texture(path)
    textures[path] = textures[path] or getTexture(path)
    return textures[path]
end

function Rack.place(panel, w, h)
    local scale = math.min(w / LIST.width, h / LIST.height)
    panel.rack = { scale = scale, x = math.floor((w - LIST.width * scale) / 2), y = math.floor((h - LIST.height * scale) / 2) }
end

function Rack.box(panel, area)
    local at = panel.rack
    local left, top = math.floor(area[1] * at.scale + 0.5), math.floor(area[2] * at.scale + 0.5)
    return at.x + left, at.y + top, math.floor((area[1] + area[3]) * at.scale + 0.5) - left, math.floor((area[2] + area[4]) * at.scale + 0.5) - top
end

function Rack.glass(panel, name)
    return Rack.box(panel, LIST.glass[name])
end

function Rack.drawBody(panel, tint)
    for i, tile in ipairs(LIST.tiles) do
        local picture = texture("media/ui/RVFHandheld/rack-" .. i .. ".png")
        if picture then
            local x, y, w, h = Rack.box(panel, tile)
            panel:drawTextureScaled(picture, x, y, w, h, 1, tint, tint, tint)
        end
    end
end

local function drawCell(panel, sheet, cell, area, alpha, tint)
    local picture = texture(sheet)
    if not picture then return end
    local x, y, w, h = Rack.box(panel, area)
    panel:drawSubTexture(picture, cell[1], cell[2], cell[3], cell[4], x, y, w, h, alpha, tint, tint, tint)
end

function Rack.drawPart(panel, name, tint, alpha)
    local cell = LIST.parts[name]
    drawCell(panel, PARTS, cell, { cell[5], cell[6], cell[3], cell[4] }, alpha or 1, tint)
end

function Rack.drawShine(panel, name, tint)
    local cell = LIST.light["shine-" .. name]
    drawCell(panel, LIGHT, cell, { cell[5], cell[6], cell[7], cell[8] }, 1, tint)
end

function Rack.drawGlow(panel, night)
    if night <= 0 then return end
    for name, cell in pairs(LIST.light) do
        if name:find("^glow") then drawCell(panel, LIGHT, cell, { cell[5], cell[6], cell[7], cell[8] }, night, 1) end
    end
end

function Rack.drawKnob(panel, stop, tint)
    Rack.drawPart(panel, "knob-" .. H.clamp(math.floor(stop + 0.5), 0, KNOB_STOPS - 1), tint)
end

function Rack.drawNeedle(panel, share, tint)
    local picture = texture(NEEDLE)
    if not picture then return end
    local at, needle = panel.rack, LIST.needle
    local angle, reach = math.rad(NEEDLE_FROM + NEEDLE_TURN * H.clamp(share, 0, 1)), needle[3] / 2 * at.scale
    local along, across = math.cos(angle) * reach, math.sin(angle) * reach
    local x, y = panel:getAbsoluteX() + at.x + needle[1] * at.scale, panel:getAbsoluteY() + at.y + needle[2] * at.scale
    panel.javaObject:DrawTexture(picture, x - along + across, y - across - along, x + along + across, y + across - along,
        x + along - across, y + across + along, x - along - across, y - across + along, tint, tint, tint, 1)
    Rack.drawPart(panel, "hub", tint)
end

function Rack.drawKeys(panel, tint)
    local now = getTimestampMs()
    for name, at in pairs(panel.pressed) do
        if now - at < HOLD_MS or panel.holding == name then Rack.drawPart(panel, "down-" .. name, tint) else panel.pressed[name] = nil end
    end
end

function Rack.press(panel, name)
    if LIST.parts["down-" .. name] then panel.pressed[name] = getTimestampMs() end
end

function Rack.hitAt(panel, x, y)
    for name, area in pairs(LIST.hits) do
        if Rack.isIn(panel, area, x, y) then return name end
    end
    return nil
end

function Rack.isIn(panel, area, x, y)
    local left, top, w, h = Rack.box(panel, area)
    return x >= left and x < left + w and y >= top and y < top + h
end

function Rack.isOnCase(panel, x, y)
    for _, glass in pairs(LIST.glass) do
        if Rack.isIn(panel, glass, x, y) then return false end
    end
    return Rack.isIn(panel, { 0, 0, LIST.width, LIST.height }, x, y)
end

function Rack.knobStopAt(panel, x, y)
    local left, top, w, h = Rack.box(panel, LIST.hits.knob)
    local angle = math.deg(math.atan2(x - left - w / 2, top + h / 2 - y))
    return H.clamp(math.floor((angle - KNOB_FROM) / KNOB_TURN * (KNOB_STOPS - 1) + 0.5), 0, KNOB_STOPS - 1)
end
