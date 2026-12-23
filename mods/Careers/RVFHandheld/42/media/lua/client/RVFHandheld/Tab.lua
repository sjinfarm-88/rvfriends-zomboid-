require "RVFHandheld/Window"

local H = RVFHandheld
if H.Tab or not H.modIsOn("RVFUI") then return end

require "RVFUI/HubBridge"
require "RVFUI/Settings"

local UI, Device, Card = RVFUI, H.Device, H.Card
if not UI or not UI.registerTab then return end

local Tab = {}
H.Tab = Tab

function Tab.open(page)
    UI.openTab("handheld", { page = page })
end

UI.registerTab({
    id = "handheld",
    title = "PDA",
    order = 35,
    icon = "media/ui/RVFHandheld/tab.png",
    create = function(player, x, y, w, h) return Device:new(x, y, w, h, player) end,
    layout = function(panel) panel:placeControls() end,
    onShow = function(panel, args)
        panel.controls = panel.rvf
        panel:onShow(args)
    end,
    onHide = function(panel) panel:onHide() end,
})

UI.Settings.addPage({ id = "handheld", title = H.text("CardTitle"), order = 60, resetLabel = H.text("CardReset"), note = H.text("CardNote"),
    why = H.text("CardOff"), enabled = function() return Card.shown ~= nil end, reset = Card.reset,
    sections = { { title = H.text("CardLook"), rows = Card.rows() } } })
