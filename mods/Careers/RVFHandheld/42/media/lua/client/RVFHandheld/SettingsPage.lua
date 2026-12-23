require "RVFHandheld/Draw"
require "RVFHandheld/Card"

local H = RVFHandheld
local Look, Draw, Card = H.Look, H.Draw, H.Card
local C = Draw.color
if H.SettingsPage then return end

local Page = {}
H.SettingsPage = Page

local WIDEST, GAP = 900, 8

local function drawRow(panel, row, x, y, w, usable)
    local line = Look.fontHeight()
    Draw.text(panel, row.label, x, y, usable and C.text or C.faint)
    y = y + line + 6
    local left = x
    for _, choice in ipairs(row.choices) do
        local id, text = choice[1], choice[2]
        local action = usable and function() row.set(id) end or nil
        left = left + Draw.button(panel, text, left, y, action, row.get() == id and "on" or nil) + GAP
    end
    if row.tip then Draw.text(panel, Look.fit(row.tip, x + w - left - GAP), left + GAP, y + 6, C.dim) end
    y = y + line + 12 + GAP * 2
    Draw.rect(panel, x, y, w, 1, C.line)
    return y + GAP * 2
end

function Page.render(panel, x, y, w)
    local usable = Card.shown ~= nil
    w = math.min(w, WIDEST)
    Draw.text(panel, H.text("CardTitle"), x, y, C.bright, UIFont.Large)
    y = y + Look.fontHeight(UIFont.Large) + 6
    y = Draw.paragraph(panel, H.text(usable and "CardNote" or "CardOff"), x, y, w, usable and C.dim or C.warn) + GAP * 2
    for _, row in ipairs(Card.rows()) do y = drawRow(panel, row, x, y, w, usable) end
    Draw.button(panel, H.text("CardReset"), x, y, usable and Card.reset or nil)
    y = y + Look.fontHeight() + 12 + GAP * 3
    Draw.paragraph(panel, H.text("MoreOptions"), x, y, w, C.dim)
end

function Page.wheel() end
