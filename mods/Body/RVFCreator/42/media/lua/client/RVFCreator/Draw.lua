require "RVFCreator/Core"

local C = RVFCreator
local D = {}
C.Draw = D

D.FONT_SMALL = UIFont.Small
D.FONT_MEDIUM = UIFont.Medium
D.FONT_LARGE = UIFont.Large
D.S = 1
D.BIG_SCREEN_H = 1300
D.BASE_SMALL = 19

local FONT_SETS = {
    small = { "Small", "Medium", "Large" },
    medium = { "Medium", "Large", "Large" },
    large = { "Large", "Large", "Large" },
}

function D.sizeName()
    local theme = RVFUI and RVFUI.Theme
    local name = theme and theme.sizeName and theme.sizeName()
    if FONT_SETS[name] then return name end
    return getCore():getScreenHeight() >= D.BIG_SCREEN_H and "medium" or "small"
end

local function fontOf(name)
    return UIFont[name] or UIFont.Large
end

function D.setSize(name)
    local set = FONT_SETS[name or D.sizeName()]
    D.FONT_SMALL, D.FONT_MEDIUM, D.FONT_LARGE = fontOf(set[1]), fontOf(set[2]), fontOf(set[3])
    D.S = math.max(1, D.height(D.FONT_SMALL) / D.BASE_SMALL)
    for _, measure in ipairs(D.measures) do measure() end
end

D.measures = {}

function D.px(n)
    return math.floor(n * D.S + 0.5)
end

function D.height(font)
    return getTextManager():getFontHeight(font)
end

function D.width(font, text)
    return getTextManager():MeasureStringX(font, text)
end

function D.rect(ui, x, y, w, h, c, a)
    ui:drawRect(x, y, w, h, a or 1, c.r, c.g, c.b)
end

function D.border(ui, x, y, w, h, c, a)
    ui:drawRectBorder(x, y, w, h, a or 1, c.r, c.g, c.b)
end

local ART = "media/ui/RVFCreator/"

function D.jobIcon(job)
    return job:getTexture() or getTexture(ART .. "job.png")
end

function D.art(ui, name, x, y, w, h, c, a)
    local tex = getTexture(ART .. name .. ".png")
    if tex then ui:drawTextureScaled(tex, x, y, w, h, a or 1, c.r, c.g, c.b) end
end

function D.round(ui, x, y, w, h, r, c, a)
    r = math.floor(math.min(r, w / 2, h / 2))
    D.art(ui, "corner_tl", x, y, r, r, c, a)
    D.art(ui, "corner_tr", x + w - r, y, r, r, c, a)
    D.art(ui, "corner_bl", x, y + h - r, r, r, c, a)
    D.art(ui, "corner_br", x + w - r, y + h - r, r, r, c, a)
    D.rect(ui, x + r, y, w - 2 * r, r, c, a)
    D.rect(ui, x, y + r, w, h - 2 * r, c, a)
    D.rect(ui, x + r, y + h - r, w - 2 * r, r, c, a)
end

function D.panel(ui, x, y, w, h)
    local c = C.color
    D.round(ui, x, y, w, h, 12, c.panel, 0.88)
    D.art(ui, "fade", x + 2, y + 2, w - 4, math.min(120, h / 2), c.white, 0.035)
    D.rect(ui, x + 12, y, w - 24, 1, c.white, 0.18)
end

function D.text(ui, text, x, y, c, font, a)
    ui:drawText(text, x, y, c.r, c.g, c.b, a or 1, font or D.FONT_SMALL)
end

function D.textRight(ui, text, x, y, c, font)
    ui:drawTextRight(text, x, y, c.r, c.g, c.b, 1, font or D.FONT_SMALL)
end

function D.textCentre(ui, text, x, y, c, font)
    ui:drawTextCentre(text, x, y, c.r, c.g, c.b, 1, font or D.FONT_SMALL)
end

local function breakWord(word, font, width)
    local parts = {}
    while #word > 1 and D.width(font, word) > width do
        local n = #word - 1
        while n > 1 and D.width(font, word:sub(1, n)) > width do n = n - 1 end
        table.insert(parts, word:sub(1, n))
        word = word:sub(n + 1)
    end
    table.insert(parts, word)
    return parts
end

function D.wrap(text, font, width)
    local lines = {}
    for para in string.gmatch((text or "") .. "\n", "(.-)\n") do
        local line = ""
        for word in string.gmatch(para, "%S+") do
            local test = line == "" and word or (line .. " " .. word)
            if D.width(font, test) <= width then
                line = test
            else
                if line ~= "" then table.insert(lines, line) end
                local parts = breakWord(word, font, width)
                for i = 1, #parts - 1 do table.insert(lines, parts[i]) end
                line = parts[#parts]
            end
        end
        table.insert(lines, line)
    end
    return lines
end

function D.plain(text)
    text = tostring(text or "")
    text = text:gsub("<br>", "\n"):gsub("<[^>]->", ""):gsub("  +", " ")
    return text
end

function D.button(ui, x, y, w, h, label, hot, filled, font)
    local c = C.color
    label = D.fit(label, font or (filled and D.FONT_MEDIUM or D.FONT_SMALL), w - D.px(8))
    if filled then
        D.rect(ui, x, y, w, h, hot and { r = 1, g = 0.78, b = 0.42 } or c.accent)
        D.textCentre(ui, label, x + w / 2, y + (h - D.height(font or D.FONT_MEDIUM)) / 2, c.ink, font or D.FONT_MEDIUM)
    else
        D.rect(ui, x, y, w, h, hot and c.rowHover or c.row)
        D.border(ui, x, y, w, h, c.line)
        D.textCentre(ui, label, x + w / 2, y + (h - D.height(font or D.FONT_SMALL)) / 2, c.text, font or D.FONT_SMALL)
    end
end

function D.inside(mx, my, x, y, w, h)
    return mx >= x and my >= y and mx < x + w and my < y + h
end

function D.chip(ui, x, y, label, on, hot, font)
    font = font or D.FONT_SMALL
    local w = D.width(font, label) + D.px(20)
    local h = D.height(font) + D.px(10)
    local c = C.color
    D.rect(ui, x, y, w, h, on and c.select or (hot and c.rowHover or c.row))
    D.border(ui, x, y, w, h, on and c.accent or c.line)
    D.text(ui, label, x + D.px(10), y + D.px(5), on and c.text or c.dim, font)
    return w, h
end

function D.wrapRow(rects, left, right, gap)
    local x, down = left, 0
    for _, r in ipairs(rects) do
        if x > left and x + r.w > right then
            x, down = left, down + r.h + gap
        end
        r.x, r.y = x, r.y + down
        x = x + r.w + gap
    end
    return rects
end

function D.rowsBottom(rects)
    local last = rects[#rects]
    return last and last.y + last.h or 0
end

function D.texture(ui, tex, x, y, w, h, a)
    if tex then ui:drawTextureScaledAspect(tex, x, y, w, h, a or 1, 1, 1, 1) end
end

D.FACE_U, D.FACE_V, D.FACE_W, D.FACE_H = 0.37, 0.0, 0.26, 0.25

function D.faceFit(tex, x, y, w, h)
    local sw, sh = tex:getWidth() * D.FACE_W, tex:getHeight() * D.FACE_H
    local scale = math.min(w / sw, h / sh)
    local dw, dh = sw * scale, sh * scale
    return x + (w - dw) / 2, y + (h - dh) / 2, dw, dh
end

function D.face(ui, tex, x, y, w, h, a, tint)
    if not tex or not ui.javaObject or not ui.javaObject.DrawSubTextureRGBA then return false end
    local tw, th = tex:getWidth(), tex:getHeight()
    local r, g, b = 1, 1, 1
    if tint then r, g, b = tint.r, tint.g, tint.b end
    local fx, fy, fw, fh = D.faceFit(tex, x, y, w, h)
    ui.javaObject:DrawSubTextureRGBA(tex, tw * D.FACE_U, th * D.FACE_V, tw * D.FACE_W, th * D.FACE_H, fx, fy, fw, fh, r, g, b, a or 1)
    return true
end

function D.bar(ui, x, y, w, h, value, max, colour)
    D.rect(ui, x, y, w, h, C.color.row)
    local f = math.max(0, math.min(1, value / max))
    if f > 0 then D.rect(ui, x, y, w * f, h, colour or C.color.accent) end
end

function D.fit(text, font, width)
    if D.width(font, text) <= width then return text end
    local cut = text
    while #cut > 1 and D.width(font, cut .. "..") > width do cut = cut:sub(1, -2) end
    return cut .. ".."
end

return D
