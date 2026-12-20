require "ISUI/Maps/ISMiniMap"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/MapNotes"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
if UI.MiniMap then return end

local Mini = {}
UI.MiniMap = Mini

local NOTES_MS = 2000
local SHOWN_NOTES = 2

local function on() return UI.options.hudMinimap == true end

function Mini.nearestLine(player)
    local ok, list = pcall(UI.MapNotes.collect, player)
    if not ok or #list == 0 then return nil end
    local sorted = UI.MapNotes.filter(list, "all", "", "nearest")
    local parts = {}
    for i = 1, math.min(SHOWN_NOTES, #sorted) do
        local n = sorted[i]
        local label = n.label ~= "" and n.label or "Note"
        table.insert(parts, label .. " " .. UI.MapNotes.distanceText(n.distance) .. " " .. n.heading)
    end
    return table.concat(parts, "    ")
end

local function wrap()
    if ISMiniMapOuter.rvfWrapped then return end
    local prerender, render = ISMiniMapOuter.prerender, ISMiniMapOuter.render
    ISMiniMapOuter.prerender = function(self)
        if not self.rvfGameColors then
            self.rvfGameColors = { bg = self.backgroundColor, border = self.borderColor }
        end
        if on() then
            self.backgroundColor = { r = C.panel.r, g = C.panel.g, b = C.panel.b, a = 0.94 }
            self.borderColor = { r = C.faint.r, g = C.faint.g, b = C.faint.b, a = 1 }
        else
            self.backgroundColor = self.rvfGameColors.bg
            self.borderColor = self.rvfGameColors.border
        end
        return prerender(self)
    end
    ISMiniMapOuter.render = function(self)
        render(self)
        if not on() then return end
        self:drawRectBorder(0, 0, self.width, 2, 1, C.accent.r, C.accent.g, C.accent.b)
        local now = getTimestampMs()
        if not self.rvfNotesAt or now - self.rvfNotesAt > NOTES_MS then
            self.rvfNotesAt = now
            local player = getSpecificPlayer(self.playerNum)
            self.rvfNotes = player and Mini.nearestLine(player) or nil
        end
        if self.rvfNotes then
            local h = Theme.fontHeight(UIFont.Small) + 6
            self:drawRect(0, self.height + 2, self.width, h, 0.88, C.panel.r, C.panel.g, C.panel.b)
            Theme.text(self, Theme.fit(self.rvfNotes, self.width - 12), 6, self.height + 5, C.dim)
        end
    end
    local titlePrerender = ISMiniMapTitleBar.prerender
    ISMiniMapTitleBar.prerender = function(self)
        if not on() then return titlePrerender(self) end
        local th = self:titleBarHeight()
        self:drawRect(1, 1, self:getWidth() - 2, th - 2, 1, C.row.r, C.row.g, C.row.b)
    end
    ISMiniMapOuter.rvfWrapped = true
end

function Mini.ensure()
    if ISMiniMapOuter then wrap() end
end

table.insert(UI.onOptionsApplied, Mini.ensure)

return Mini
