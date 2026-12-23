require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
if UI.InventoryDraw then return end

local Draw = { unit = 1 }
UI.InventoryDraw = Draw

local ROUND = "media/ui/NeatUI/DefaultPanel/InnerPanel_BG.png"
local ART = "media/ui/RVFUI/rvf_"
local TICK = "media/ui/Tick_Mark-10.png"
local DESIGN_FONT = 14.25
local WRAPS = 400

Draw.STRIPS = {
    weapons = { r = 0.86, g = 0.32, b = 0.30 }, ammo = { r = 0.94, g = 0.76, b = 0.27 }, food = { r = 0.42, g = 0.76, b = 0.36 },
    medical = { r = 0.93, g = 0.57, b = 0.71 }, clothing = { r = 0.64, g = 0.64, b = 0.62 }, bags = { r = 0.30, g = 0.71, b = 0.69 },
    tools = { r = 0.38, g = 0.60, b = 0.90 },
}

function Draw.measure()
    local small = getTextManager():getFontHeight(UIFont.Small)
    Draw.unit = math.max(getCore():getScreenHeight() / 1080, small / DESIGN_FONT)
end

local function px(n) return math.floor(n * Draw.unit + 0.5) end
Draw.px = px

local function high(font) return ViewpointUI.UI.Theme.fontHeight(font) end
Draw.high = high

function Draw.wide(font, value) return ViewpointUI.UI.Theme.textWidth(font, value) end

function Draw.art(ui, name, x, y, w, h, a, c)
    local tex = UI.Theme.texture(ART .. name .. ".png")
    if tex then ui:drawTextureScaled(tex, x, y, w, h, a, c.r, c.g, c.b) end
end

function Draw.round(ui, x, y, w, h, a, c) UI.Theme.panel(ui, ROUND, x, y, w, h, a, c) end

function Draw.text(ui, value, x, y, c, font) ui:drawText(tostring(value), x, y, c.r, c.g, c.b, 1, font) end

function Draw.textRight(ui, value, x, y, c, font) ui:drawTextRight(tostring(value), x, y, c.r, c.g, c.b, 1, font) end

function Draw.edge(ui, r, a, c) ui:drawRectBorder(r.x, r.y, r.w, r.h, a, c.r, c.g, c.b) end

local wraps, wrapCount = {}, 0

function Draw.lines(value, font, width, most)
    local key = value .. "|" .. width .. "|" .. most .. "|" .. tostring(font)
    if wraps[key] then return wraps[key] end
    local out, line = {}, ""
    for word in string.gmatch(value, "%S+") do
        local longer = line == "" and word or line .. " " .. word
        if line ~= "" and Draw.wide(font, longer) > width then
            out[#out + 1] = line
            line = word
        else
            line = longer
        end
    end
    out[#out + 1] = line
    if #out > most then
        out[most] = out[most] .. " " .. out[most + 1]
        for i = #out, most + 1, -1 do out[i] = nil end
    end
    for i, one in ipairs(out) do out[i] = UI.Theme.fit(one, width, font) end
    if wrapCount > WRAPS then wraps, wrapCount = {}, 0 end
    wraps[key], wrapCount = out, wrapCount + 1
    return out
end

function Draw.fit(value, width, font) return Draw.lines(tostring(value), font, math.floor(width), 1)[1] end

function Draw.chipOf(item)
    local Filter = ViewpointUI.Inventory.Filter
    local category = Filter.category(item)
    for _, chip in ipairs(Filter.chips) do
        if chip.id ~= "all" and chip.test(item, category) then return chip end
    end
end

function Draw.level(share)
    local C = ViewpointUI.UI.Theme.color
    return share < 0.25 and C.danger or share < 0.5 and C.accent or C.good
end

function Draw.bar(ui, x, y, w, h, share, c)
    share = math.max(0, math.min(1, share))
    c = c or Draw.level(share)
    ui:drawRect(x, y, w, h, 0.14, 1, 1, 1)
    ui:drawRect(x, y, math.max(1, math.floor(w * share)), h, 1, c.r, c.g, c.b)
end

function Draw.star(ui, x, y, size)
    local tex, c = UI.Theme.texture(UI.Theme.tex.star), ViewpointUI.UI.Theme.color.accent
    if tex then ui:drawTextureScaled(tex, x, y, size, size, 1, 1, 1, 1) else Draw.text(ui, "*", x, y, c, UIFont.Small) end
end

function Draw.tick(ui, x, y, size)
    local tex = UI.Theme.texture(TICK)
    if tex then ui:drawTextureScaled(tex, x, y, size, size, 1, 1, 1, 1) end
end

function Draw.kilos(weight) return string.format(weight < 0.095 and "%.2f kg" or "%.1f kg", weight) end

return Draw
