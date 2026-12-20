require "RVFCreator/Core"

local C = RVFCreator
local D = {}
C.Draw = D

D.FONT_SMALL = UIFont.Small
D.FONT_MEDIUM = UIFont.Medium
D.FONT_LARGE = UIFont.Large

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

function D.text(ui, text, x, y, c, font, a)
    ui:drawText(text, x, y, c.r, c.g, c.b, a or 1, font or D.FONT_SMALL)
end

function D.textRight(ui, text, x, y, c, font)
    ui:drawTextRight(text, x, y, c.r, c.g, c.b, 1, font or D.FONT_SMALL)
end

function D.textCentre(ui, text, x, y, c, font)
    ui:drawTextCentre(text, x, y, c.r, c.g, c.b, 1, font or D.FONT_SMALL)
end

function D.wrap(text, font, width)
    local lines = {}
    for para in string.gmatch((text or "") .. "\n", "(.-)\n") do
        local line = ""
        for word in string.gmatch(para, "%S+") do
            local test = line == "" and word or (line .. " " .. word)
            if line ~= "" and D.width(font, test) > width then
                table.insert(lines, line)
                line = word
            else
                line = test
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
    if filled then
        D.rect(ui, x, y, w, h, hot and { r = 1, g = 0.65, b = 0.28 } or c.accent)
        D.textCentre(ui, label, x + w / 2, y + (h - D.height(font or D.FONT_MEDIUM)) / 2, { r = 0.1, g = 0.06, b = 0.02 }, font or D.FONT_MEDIUM)
    else
        D.rect(ui, x, y, w, h, hot and c.rowHover or c.row)
        D.border(ui, x, y, w, h, c.line)
        D.textCentre(ui, label, x + w / 2, y + (h - D.height(font or D.FONT_SMALL)) / 2, c.text, font or D.FONT_SMALL)
    end
end

function D.inside(mx, my, x, y, w, h)
    return mx >= x and my >= y and mx < x + w and my < y + h
end

return D
