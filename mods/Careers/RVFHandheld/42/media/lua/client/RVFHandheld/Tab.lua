require "RVFHandheld/Card"

local H = RVFHandheld
if H.Tab or not H.modIsOn("RVFUI") then return end

require "RVFUI/Settings"

local UI, Card = RVFUI, H.Card
if not UI or not UI.Settings then return end

H.Tab = true
UI.Settings.addPage({ id = "handheld", title = H.text("CardTitle"), order = 60, resetLabel = H.text("CardReset"), note = H.text("CardNote"),
    why = H.text("CardOff"), enabled = function() return Card.shown ~= nil end, reset = Card.reset,
    sections = { { title = H.text("CardLook"), rows = Card.rows() } } })
