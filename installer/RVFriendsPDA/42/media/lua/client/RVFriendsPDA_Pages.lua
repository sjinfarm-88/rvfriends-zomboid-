require 'ISUI/ISPanel'
require 'RVFriendsPDA_Client'

local R = RVFriendsPDA
local C = R.Client
local Pages = { instances = {} }
R.Pages = Pages

local W, H = 660, 420
local OFF = -20000
local REFRESH = { convoy = 3, crew = 10 }
local COMMAND = { convoy = 'Convoy', crew = 'Crew' }

local function now() return getTimestampMs() / 1000 end

local FALLBACK = {
    panel = { .014, .046, .032 }, edge = { .17, .50, .34 }, row = { .018, .062, .042 }, rowHeader = { .030, .092, .062 },
    text = { .84, .95, .87 }, muted = { .50, .66, .57 }, accent = { .62, .97, .75 },
}
local AMBER = { 1, .72, .30 }
local RED = { 1, .38, .32 }
local CYAN = { .35, .85, 1 }

local function palette()
    local ok, D = pcall(require, 'PRPGE_PDA')
    return ok and type(D) == 'table' and type(D.P) == 'table' and D.P or FALLBACK
end

local function vehicleName(script)
    if not script then return nil end
    local s = getText('IGUI_VehicleName' .. script)
    if s == 'IGUI_VehicleName' .. script then return script end
    return s
end

local DIRS = { 'E', 'SE', 'S', 'SW', 'W', 'NW', 'N', 'NE' }
local function direction(dx, dy)
    local i = math.floor(math.atan2(dy, dx) / (math.pi / 4) + 0.5)
    if i < 0 then i = i + 8 end
    if i >= 8 then i = i - 8 end
    return DIRS[i + 1]
end

local function distanceText(d)
    if d < 1000 then return string.format('%d m', math.floor(d + 0.5)) end
    return string.format('%.1f km', d / 1000)
end

local Page = ISPanel:derive('RVFriendsPDAPage')

function Page:new(kind)
    local o = ISPanel.new(self, OFF, OFF, W, H)
    o.kind = kind
    o.background = false
    o.list = {}
    o.askedAt = 0
    o.openedAt = now()
    return o
end

function Page:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if Pages.instances[self.kind] == self then Pages.instances[self.kind] = nil end
end
Page.onCloseX = Page.close

function Page:prerender()
    if self._pdaDock then
        self.wasDocked = true
    elseif self.wasDocked or now() - self.openedAt > 15 then
        self:close()
        return
    end
    if now() - self.askedAt >= REFRESH[self.kind] then
        self.askedAt = now()
        C.Ask(COMMAND[self.kind])
    end
end

function Page:text(s, x, y, c, font, a)
    self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, font or UIFont.Small)
end

function Page:textRight(s, x, y, c, font)
    self:drawTextRight(tostring(s), x, y, c[1], c[2], c[3], 1, font or UIFont.Small)
end

function Page:box(x, y, w, h, c, a)
    self:drawRect(x, y, w, h, a or 1, c[1], c[2], c[3])
end

function Page:frame(x, y, w, h, c)
    self:drawRectBorder(x, y, w, h, 1, c[1], c[2], c[3])
end

function Page:ring(cx, cy, r, c, a)
    for i = 0, 71 do
        local t = i / 72 * math.pi * 2
        self:drawRect(cx + math.cos(t) * r, cy + math.sin(t) * r, 1, 1, a, c[1], c[2], c[3])
    end
end

function Page:bar(x, y, w, h, share, c, P)
    self:box(x, y, w, h, P.row)
    self:box(x, y, math.max(0, math.min(1, share or 0)) * w, h, c)
end

function Page:render()
    if not self:isVisible() or self.x <= OFF / 2 then return end
    local P = palette()
    self:box(0, 0, self.width, self.height, P.panel)
    self:frame(0, 0, self.width, self.height, P.edge)
    if self.kind == 'convoy' then self:renderConvoy(P) else self:renderCrew(P) end
end

function Page:me()
    local p = getSpecificPlayer(0)
    return p and p:getX() or 0, p and p:getY() or 0, p and p:getUsername() or ''
end

function Page:renderConvoy(P)
    local mx, my, myName = self:me()
    local list = self.list
    self:text(C.Text('ConvoyTitle', 'CONVOY'), 14, 10, P.accent, UIFont.Medium)
    self:textRight(string.format(C.Text('ConvoyOnline', '%d on the net'), #list), self.width - 14, 14, P.muted)

    local cx, cy, radius = 150, 220, 125
    local far = 250
    for _, e in ipairs(list) do
        far = math.max(far, math.sqrt((e.x - mx) ^ 2 + (e.y - my) ^ 2))
    end
    far = far * 1.15
    self:box(cx - radius - 6, cy - radius - 6, radius * 2 + 12, radius * 2 + 12, P.rowHeader, .6)
    for k = 1, 3 do self:ring(cx, cy, radius * k / 3, P.edge, .8) end
    self:box(cx - radius, cy, radius * 2, 1, P.edge, .5)
    self:box(cx, cy - radius, 1, radius * 2, P.edge, .5)
    self:text('N', cx - 4, cy - radius - 20, P.muted)
    self:text(distanceText(far), cx + radius - 50, cy + radius + 6, P.muted)

    for _, e in ipairs(list) do
        local dx, dy = (e.x - mx) / far * radius, (e.y - my) / far * radius
        local col = e.u == myName and P.accent or (e.vehicle and AMBER or CYAN)
        self:box(cx + dx - 3, cy + dy - 3, 7, 7, col)
        if e.u ~= myName then self:text(e.name or e.u, cx + dx + 6, cy + dy - 7, col) end
    end

    local x, y, w = 300, 44, self.width - 314
    for i, e in ipairs(list) do
        if y + 66 > self.height then break end
        self:box(x, y, w, 62, i % 2 == 0 and P.row or P.rowHeader)
        local mine = e.u == myName
        self:text(e.name or e.u, x + 10, y + 6, mine and P.accent or P.text)
        if not mine then
            local d = math.sqrt((e.x - mx) ^ 2 + (e.y - my) ^ 2)
            self:textRight(distanceText(d) .. ' ' .. direction(e.x - mx, e.y - my), x + w - 10, y + 6, P.muted)
        end
        local status
        if e.vehicle then
            local seat = e.driver and C.Text('Driving', 'Driving') or C.Text('Riding', 'Riding in')
            status = seat .. ' ' .. vehicleName(e.vehicle) .. '  ' .. tostring(e.speed or 0) .. ' km/h'
            if e.towing then status = status .. '  +' .. vehicleName(e.towing) end
        else
            status = C.Text('OnFoot', 'On foot')
        end
        self:text(status, x + 10, y + 24, e.vehicle and AMBER or P.muted)
        self:text(C.Text('Health', 'Health'), x + 10, y + 42, P.muted)
        local hp = (e.health or 100) / 100
        self:bar(x + 64, y + 46, 90, 6, hp, hp < .4 and RED or P.accent, P)
        if e.fuel then
            self:text(C.Text('Fuel', 'Fuel'), x + 170, y + 42, P.muted)
            self:bar(x + 210, y + 46, 90, 6, e.fuel, e.fuel < .2 and RED or AMBER, P)
        end
        y = y + 68
    end
end

local COLUMNS = {
    { key = 'ColName', fb = 'Survivor', x = 10 },
    { key = 'ColCareer', fb = 'Career', x = 170 },
    { key = 'ColLevel', fb = 'Lv', x = 330, right = true },
    { key = 'ColKills', fb = 'Kills', x = 395, right = true },
    { key = 'ColDays', fb = 'Days', x = 450, right = true },
    { key = 'ColKm', fb = 'Km driven', x = 530, right = true },
    { key = 'ColMissions', fb = 'Missions', x = 600, right = true },
}

function Page:renderCrew(P)
    self:text(C.Text('CrewTitle', 'CREW BOARD'), 14, 10, P.accent, UIFont.Medium)
    local list = self.list
    self:textRight(string.format(C.Text('CrewCount', '%d survivors'), #list), self.width - 14, 14, P.muted)
    local x, y, w = 10, 44, self.width - 20
    self:box(x, y, w, 22, P.rowHeader)
    for _, col in ipairs(COLUMNS) do
        local label = C.Text(col.key, col.fb)
        if col.right then self:textRight(label, x + col.x + 30, y + 4, P.muted) else self:text(label, x + col.x, y + 4, P.muted) end
    end
    y = y + 26
    local hoursNow = self.hoursNow or 0
    for i, e in ipairs(list) do
        if y + 26 > self.height then break end
        self:box(x, y, w, 24, i % 2 == 0 and P.row or P.panel)
        self:box(x + 2, y + 9, 6, 6, e.online and P.accent or P.edge)
        self:text(e.name or e.u, x + 14, y + 4, e.online and P.text or P.muted)
        self:text(e.career or '', x + 170, y + 4, P.muted)
        local values = { e.level or '-', e.kills or 0, math.floor((e.hours or 0) / 24), string.format('%.1f', e.km or 0), e.done or 0 }
        for k = 3, #COLUMNS do self:textRight(values[k - 2], x + COLUMNS[k].x + 30, y + 4, P.text) end
        if not e.online and e.seen then
            local ago = hoursNow - e.seen
            local s = ago < 24 and string.format(C.Text('SeenHours', '%dh ago'), math.floor(ago)) or string.format(C.Text('SeenDays', '%dd ago'), math.floor(ago / 24))
            self:textRight(s, x + w - 6, y + 4, P.muted)
        end
        y = y + 26
    end
end

local function sortConvoy(a, b) return (a.name or a.u) < (b.name or b.u) end
local function sortCrew(a, b)
    if a.online ~= b.online then return a.online end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    return (a.name or a.u) < (b.name or b.u)
end

local function copyList(args, order)
    local out = {}
    for _, e in ipairs(args.list or {}) do out[#out + 1] = e end
    table.sort(out, order)
    return out
end

C.Listen('Convoy', function(args)
    local page = Pages.instances.convoy
    if page then page.list = copyList(args, sortConvoy) end
end)

C.Listen('Crew', function(args)
    local page = Pages.instances.crew
    if page then
        page.list = copyList(args, sortCrew)
        page.hoursNow = args.now
    end
end)

function Pages.Get(kind)
    local page = Pages.instances[kind]
    if page then return page end
    page = Page:new(kind)
    page:initialise()
    page:addToUIManager()
    page:setVisible(false)
    Pages.instances[kind] = page
    return page
end

local function dockEntry(kind, key, fallback, icon)
    return {
        get = function() return Pages.instances[kind] end,
        forget = function() Pages.instances[kind] = nil end,
        key = key, fallback = fallback, icon = icon,
    }
end

local okD, D = pcall(require, 'PRPGE_PDA')
if okD and type(D) == 'table' and type(D.DOCK) == 'table' then
    table.insert(D.DOCK, dockEntry('convoy', 'RVFPDA_ScreenConvoy', 'CONVOY', 'Trader'))
    table.insert(D.DOCK, dockEntry('crew', 'RVFPDA_ScreenCrew', 'CREW BOARD', 'Mail'))
end

return Pages
