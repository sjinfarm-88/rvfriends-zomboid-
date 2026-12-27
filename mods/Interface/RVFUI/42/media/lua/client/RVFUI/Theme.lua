require "RVFUI/Core"

local UI = RVFUI
if UI.Theme then return end

local Theme = {}
UI.Theme = Theme

Theme.tex = {
    window = "media/ui/RVFUI/rvf_window.png",
    title = "media/ui/RVFUI/rvf_title.png",
    inner = "media/ui/RVFUI/rvf_panel.png",
    star = "media/ui/FavoriteStar.png",
    disc = "media/ui/RVFUI/rvf_disc.png",
}

Theme.color = {
    accent = { r = 0.95, g = 0.55, b = 0.15 },
    text = { r = 0.92, g = 0.91, b = 0.88 },
    dim = { r = 0.62, g = 0.60, b = 0.56 },
    faint = { r = 0.40, g = 0.38, b = 0.35 },
    panel = { r = 0.10, g = 0.095, b = 0.09 },
    row = { r = 0.16, g = 0.15, b = 0.14 },
    select = { r = 0.42, g = 0.28, b = 0.12 },
    good = { r = 0.45, g = 0.80, b = 0.40 },
    warn = { r = 0.92, g = 0.38, b = 0.28 },
    water = { r = 0.35, g = 0.60, b = 0.90 },
    glass = { r = 0.05, g = 0.055, b = 0.06 },
    amber = { r = 0.94, g = 0.69, b = 0.30 },
}

Theme.category = {
    all = { r = 0.70, g = 0.68, b = 0.64 },
    starred = { r = 0.95, g = 0.75, b = 0.25 },
    weapons = { r = 0.85, g = 0.33, b = 0.28 },
    ammo = { r = 0.80, g = 0.64, b = 0.24 },
    wear = { r = 0.45, g = 0.58, b = 0.85 },
    food = { r = 0.40, g = 0.72, b = 0.40 },
    medical = { r = 0.92, g = 0.45, b = 0.55 },
    tools = { r = 0.58, g = 0.60, b = 0.64 },
    materials = { r = 0.66, g = 0.52, b = 0.36 },
    books = { r = 0.55, g = 0.45, b = 0.80 },
    other = { r = 0.50, g = 0.48, b = 0.45 },
}

local cache = {}
local function texture(path)
    if cache[path] == nil then
        local ok, tex = pcall(getTexture, path)
        cache[path] = (ok and tex) or false
    end
    return cache[path] or nil
end
Theme.texture = texture

function Theme.panel(ui, path, x, y, w, h, a, c)
    if w <= 0 or h <= 0 then return end
    c = c or Theme.color.panel
    local nine = NinePatchTexture and NinePatchTexture.getSharedTexture(path)
    if nine then
        nine:render(ui:getAbsoluteX() + x, ui:getAbsoluteY() + y, w, h, c.r, c.g, c.b, a * (ui.fadeAlpha or 1))
    else
        ui:drawRect(x, y, w, h, a, c.r, c.g, c.b)
    end
end

function Theme.temperature(celsius)
    return Temperature.getTemperatureString(celsius)
end

function Theme.hint(ui, text, x, y, w)
    text = Theme.fit(text, w - 16)
    if text == "" then return end
    local c = Theme.color.row
    ui:drawRect(x, y - 2, Theme.textWidth(text) + 16, Theme.fontHeight() + 4, 0.9, c.r, c.g, c.b)
    Theme.text(ui, text, x + 8, y, Theme.color.faint)
end

local FONT_SETS = { small = { "Small", "Medium" }, medium = { "Medium", "Large" }, large = { "Large", "Large" } }
local BIG_SCREEN_H = 1300

function Theme.sizeName()
    local pick = UI.options and UI.options.textSize or 1
    if pick == 2 then return "small" elseif pick == 3 then return "medium" elseif pick == 4 then return "large" end
    return getCore():getScreenHeight() >= BIG_SCREEN_H and "medium" or "small"
end

local function fontOf(name)
    return UIFont[name] or UIFont.Medium or UIFont.Small
end

function Theme.font() return fontOf(FONT_SETS[Theme.sizeName()][1]) end
function Theme.titleFont() return fontOf(FONT_SETS[Theme.sizeName()][2]) end

local FONT_LADDER = { "Small", "Medium", "Large" }
function Theme.fontShift(shift)
    local base = FONT_SETS[Theme.sizeName()][1]
    local at = 1
    for i, name in ipairs(FONT_LADDER) do if name == base then at = i end end
    return fontOf(FONT_LADDER[math.max(1, math.min(#FONT_LADDER, at + (shift or 0)))])
end

function Theme.scale()
    return Theme.fontHeight() / math.max(1, getTextManager():getFontHeight(UIFont.Small))
end

function Theme.fontHeight(font)
    return getTextManager():getFontHeight(font or Theme.font())
end

function Theme.textWidth(text, font)
    return getTextManager():MeasureStringX(font or Theme.font(), tostring(text))
end

function Theme.fit(text, maxWidth, font)
    if type(text) == "table" then
        for i = 1, #text - 1 do if Theme.textWidth(text[i], font) <= maxWidth then return text[i] end end
        text = text[#text]
    end
    text = tostring(text)
    if Theme.textWidth(text, font) <= maxWidth then return text end
    local fits, tooLong = 0, #text
    while tooLong - fits > 1 do
        local try = math.floor((fits + tooLong) / 2)
        if Theme.textWidth(text:sub(1, try) .. "...", font) <= maxWidth then fits = try else tooLong = try end
    end
    if fits == 0 then return "" end
    return (text:sub(1, fits):gsub("%s+$", "")) .. "..."
end

function Theme.text(ui, text, x, y, c, a, font)
    ui:drawText(tostring(text), x, y, c.r, c.g, c.b, a or 1, font or ui.rvfFont or Theme.font())
end

function Theme.textRight(ui, text, x, y, c, a, font)
    ui:drawTextRight(tostring(text), x, y, c.r, c.g, c.b, a or 1, font or ui.rvfFont or Theme.font())
end
