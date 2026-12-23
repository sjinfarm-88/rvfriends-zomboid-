require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "RVFHandheld/Home"
require "RVFHandheld/JobPage"
require "RVFHandheld/MapPage"
require "RVFHandheld/GaragePage"
require "RVFHandheld/PerkPage"
require "RVFHandheld/SettingsPage"

local H = RVFHandheld
local Look = H.Look
local State, Draw = H.State, H.Draw
local C = Draw.color
if H.Device then return end

local SHELL, SCREEN, KEYS = 16, 14, 46
local PAGES = { { id = "home", view = H.Home }, { id = "jobs", view = H.JobPage }, { id = "map", view = H.MapPage }, { id = "garage", view = H.GaragePage },
    { id = "perks", view = H.PerkPage }, { id = "settings", view = H.SettingsPage } }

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

function Device:restMouse()
    self.restedAt = self:getMouseX() .. "," .. self:getMouseY()
end

function Device:showPage(id)
    self.page = id
    self:restMouse()
    self:logPage()
    self:placeControls()
    if id ~= "perks" and id ~= "settings" then H.Work.refresh() end
end

function Device:showJob(job)
    H.JobPage.selected = job.id
    self:showPage("jobs")
end

function Device:showPlaceOnMap(kind, id, spot, thing)
    self:showPage("map")
    H.MapPage.show(kind, id, spot, thing)
end

function Device:showJobOnMap(job, stop)
    self:showPlaceOnMap("job", job.id, stop, job)
end

function Device:showRoad(road)
    H.PerkPage.road, H.PerkPage.scroll = road, 0
    self:restMouse()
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
    local top = SHELL + SCREEN + Look.fontHeight() + 12 + 10
    return SHELL + SCREEN, top, self.width - (SHELL + SCREEN) * 2, self.height - top - KEYS - SCREEN
end

local function newBox(hint)
    local box = ISTextEntryBox:new("", 0, 0, 100, Look.fontHeight() + 12)
    box.font = Look.font()
    box:initialise()
    box:instantiate()
    box:setPlaceholderText(H.text(hint))
    box:setClearButton(true)
    box.javaObject:setCentreVertically(true)
    return box
end

function Device:addControls()
    if self.searchBox or not self.controls then return end
    self.searchBox, self.signBox = newBox("Search"), newBox("SignText")
    self.searchBox.onTextChange = function() H.PerkPage.setSearch(self.searchBox:getInternalText() or "") end
    self.controls.addControl(self.searchBox)
    self.controls.addControl(self.signBox)
    self.map = H.MapPage.newView()
    self.controls.addControl(self.map)
    self:placeControls()
end

function Device:placeControls()
    if not self.searchBox then return end
    local x, y, w = self:screen()
    self.searchWidth = math.floor(w * 0.18)
    self.controls.placeControl(self.searchBox, x, y, self.searchWidth, Look.fontHeight() + 12)
    self.searchBox:setVisible(self.page == "perks")
    self.signBox:setVisible(false)
    self.map:setVisible(self.page == "map")
end

function Device:placeMap(x, y, w, h)
    self.controls.placeControl(self.map, x, y, w, h)
    self.map:firstLook()
end

function Device:placeSignBox(x, y, w)
    self.controls.placeControl(self.signBox, x, y, w, Look.fontHeight() + 12)
    self.signBox:setVisible(true)
end

function Device:takeSignText()
    local text = self.signBox:getInternalText() or ""
    self.signBox:setText("")
    return text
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
    Draw.text(self, "RVF", SHELL + 6, y - Look.fontHeight() / 2, C.edge)
    if not self.onClose then return end
    local width, height = Draw.buttonSize(H.text("Close"))
    Draw.button(self, H.text("Close"), self.width - SHELL - width, y - height / 2, self.onClose)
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
    Draw.rect(self, SHELL, y + Look.fontHeight() + 18, self.width - SHELL * 2, 1, C.line)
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

function Device:isOnGlass(x, y)
    return x >= SHELL and x < self.width - SHELL and y >= SHELL and y < self.height - KEYS
end

function Device:press(x, y)
    local hit = Draw.Hits.at(self, x, y)
    if hit then hit.action() end
    return hit ~= nil
end

function Device:onMouseDown(x, y)
    self:press(x, y)
    return true
end

function Device:onMouseWheel(del)
    for _, page in ipairs(PAGES) do
        if page.id == self.page then page.view.wheel(del) end
    end
    return true
end

function Device:onShow(args)
    self:addControls()
    self:showPage(args and args.page or self.page)
end

function Device:onHide()
    if not self.loggedPage then return end
    H.log("PDA closed: " .. self.loggedPage)
    self.loggedPage = nil
end
