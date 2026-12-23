require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "RVFHandheld/Home"
require "RVFHandheld/PerkPage"

local H = RVFHandheld
local UI = RVFUI
local Theme = UI.Theme
local State, Draw = H.State, H.Draw
local C = Draw.color
if H.Device then return end

local SHELL, SCREEN, KEYS = 16, 14, 46
local PAGES = { { id = "home", view = H.Home }, { id = "perks", view = H.PerkPage } }

local Device = ISPanel:derive("RVFHandheldDevice")
H.Device = Device

function Device:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.player = player
    o.page = "home"
    o.hits = {}
    return o
end

function Device:logPage()
    if self.loggedPage == self.page then return end
    H.log("PDA " .. (self.loggedPage and "page: " or "opened: ") .. self.page)
    self.loggedPage = self.page
end

function Device:showPage(id)
    self.page = id
    self:logPage()
    self:placeSearch()
end

function Device:showRoad(road)
    H.PerkPage.road, H.PerkPage.scroll = road, 0
end

function Device:pick(perk)
    H.PerkPage.selected = H.PerkPage.selected ~= perk and perk or nil
end

function Device:showPerk(perk)
    H.PerkPage.selected = perk
    self:showRoad(perk.road and H.roadById[perk.road] or nil)
    self:showPage("perks")
end

function Device:screen()
    local top = SHELL + SCREEN + Theme.fontHeight() + 12 + 10
    return SHELL + SCREEN, top, self.width - (SHELL + SCREEN) * 2, self.height - top - KEYS - SCREEN
end

function Device:addSearch()
    if self.searchBox or not self.rvf then return end
    local box = ISTextEntryBox:new("", 0, 0, 100, Theme.fontHeight() + 12)
    box.font = Theme.font()
    box:initialise()
    box:instantiate()
    box:setPlaceholderText(H.text("Search"))
    box:setClearButton(true)
    box.onTextChange = function() H.PerkPage.setSearch(box:getInternalText() or "") end
    self.searchBox = box
    self.rvf.addControl(box)
    self:placeSearch()
end

function Device:placeSearch()
    if not self.searchBox then return end
    local x, y, w = self:screen()
    self.searchWidth = math.floor(w * 0.18)
    self.rvf.placeControl(self.searchBox, x, y, self.searchWidth, Theme.fontHeight() + 12)
    self.searchBox:setVisible(self.page == "perks")
end

function Device:drawShell()
    local w, h = self.width, self.height
    Draw.rect(self, 0, 0, w, h, C.shell)
    Draw.rect(self, 0, 0, w, 2, C.edge)
    Draw.rect(self, 0, 0, 2, h, C.edge)
    Draw.rect(self, 0, h - 2, w, 2, C.ink)
    Draw.rect(self, w - 2, 0, 2, h, C.ink)
    for _, x in ipairs({ 5, w - 11 }) do
        for _, y in ipairs({ 5, h - 11 }) do Draw.disc(self, x + 3, y + 3, 3, C.edge) end
    end
    Draw.rect(self, SHELL - 2, SHELL - 2, w - SHELL * 2 + 4, h - SHELL - KEYS + 4, C.ink)
    Draw.rect(self, SHELL, SHELL, w - SHELL * 2, h - SHELL - KEYS, C.glass)
    self:drawKeys()
end

function Device:drawKeys()
    local middle, y = self.width / 2, self.height - KEYS / 2
    for _, side in ipairs({ -1, 1 }) do Draw.rect(self, middle + side * 78 - 34, y - 6, 68, 12, C.ink) end
    local over = Draw.isOver(self, middle - 30, y - 16, 60, 32)
    Draw.disc(self, middle, y, 17, C.ink)
    Draw.disc(self, middle, y, over and 16 or 14, C.key)
    Draw.Hits.add(self, middle - 30, y - 16, 60, 32, function() self:showPage(self.page == "home" and "perks" or "home") end)
    Draw.text(self, "RVF", SHELL + 6, y - Theme.fontHeight() / 2, C.edge)
end

function Device:drawStatus()
    local x, y, right = SHELL + SCREEN, SHELL + 8, self.width - SHELL - SCREEN
    for _, page in ipairs(PAGES) do
        local w = Draw.button(self, H.text("Page_" .. page.id), x, y, function() self:showPage(page.id) end, self.page == page.id and "on" or nil)
        x = x + w + 6
    end
    local level = H.levelFor(State.xp)
    Draw.right(self, H.text("Status", tostring(level), tostring(State.points()), getGameTime():getHour() .. ":"
        .. string.format("%02d", getGameTime():getMinutes())), right, y + 6, C.dim)
    Draw.rect(self, SHELL, y + Theme.fontHeight() + 18, self.width - SHELL * 2, 1, C.line)
end

function Device:prerender()
    Draw.Hits.clear(self)
    self:drawShell()
end

function Device:render()
    self:drawStatus()
    local x, y, w, h = self:screen()
    if not State.ready then
        Draw.centered(self, H.text("Connecting"), self.width / 2, self.height / 2, C.dim)
        return
    end
    for _, page in ipairs(PAGES) do
        if page.id == self.page then page.view.render(self, x, y, w, h) end
    end
end

function Device:onMouseDown(x, y)
    local hit = Draw.Hits.at(self, x, y)
    if hit then hit.action() end
    return true
end

function Device:onMouseWheel(del)
    for _, page in ipairs(PAGES) do
        if page.id == self.page then page.view.wheel(del) end
    end
    return true
end

function Device:onShow(args)
    self:addSearch()
    if args and args.page then self.page = args.page end
    self:logPage()
    self:placeSearch()
end

function Device:onHide()
    if not self.loggedPage then return end
    H.log("PDA closed: " .. self.loggedPage)
    self.loggedPage = nil
end

UI.registerTab({
    id = "handheld",
    title = "PDA",
    order = 35,
    icon = "media/ui/RVFHandheld/tab.png",
    create = function(player, x, y, w, h) return Device:new(x, y, w, h, player) end,
    layout = function(panel) panel:placeSearch() end,
    onShow = function(panel, args) panel:onShow(args) end,
    onHide = function(panel) panel:onHide() end,
})
