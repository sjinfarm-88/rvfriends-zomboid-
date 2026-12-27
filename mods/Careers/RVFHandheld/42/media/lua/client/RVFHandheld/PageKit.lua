require "RVFHandheld/Glass"
require "RVFHandheld/Me"
require "RVFHandheld/Work"

local H = RVFHandheld
local Glass, Me = H.Glass, H.Me
local C = Glass.color
if H.Pages then return end

local Pages = {}
H.Pages = Pages

Pages.TAB_OF_STATION = { crew = "crew", news = "mail", cb = "stations", wx = "weather" }

local KEYS = { home = true, map = true, body = true, rig = true, jobs = true, radio = true, skills = true, shop = true, bank = true, play = true, notes = true, set = true }
local labels = {}
local LEAST_LINE, MOST_LINE = 44, 66

function Pages.isKey(name)
    return KEYS[name] == true
end

function Pages.add(id, page)
    Pages[id] = page
    page.byId = {}
    for _, key in ipairs(page.keys) do page.byId[key.id] = key end
end

function Pages.first(id)
    for _, key in ipairs(Pages[id].keys) do
        if not key.run then return key.id end
    end
    return nil
end

function Pages.asksServer(id)
    return Pages[id].asks == true
end

function Pages.labels(id)
    if not labels[id] then
        labels[id] = {}
        for i, key in ipairs(Pages[id].keys) do labels[id][i] = H.text("Key_" .. key.id) end
    end
    return labels[id]
end

function Pages.isOn(panel, i)
    local key = Pages[panel.page].keys[i]
    if key.isOn then return key.isOn() end
    return panel.tab == key.id
end

function Pages.isSwitch(panel, i)
    return Pages[panel.page].keys[i].isSwitch == true
end

function Pages.isLater(panel, i)
    return Pages[panel.page].keys[i].later ~= nil
end

function Pages.pushSoft(panel, i)
    local key = Pages[panel.page].keys[i]
    if not key then return end
    if key.onPush then key.onPush() end
    if key.run then key.run(panel) else panel:showTab(key.id) end
end

local function drawLater(icon, text)
    return function(panel, x, y, w, h)
        local cx, cy = x + w / 2, y + h * 0.34
        Glass.arc(panel, cx, cy, 92, 0, 360, 3, C.line)
        Glass.icon(panel, icon, cx, cy, 104, C.high)
        Glass.text(panel, "head", 36, H.text("NotYet"), cx, y + h * 0.54, C.ink, "middle")
        Glass.centered(panel, "body", 25, text, cx, y + h * 0.66, w * 0.8, C.sub)
    end
end

function Pages.later(page, key)
    return { note = H.text("LaterNote"), draw = drawLater(key.icon or page.icon, H.text("Later_" .. key.later)) }
end

function Pages.model(panel, id, tab)
    local page = Pages[id]
    local key = page.byId[tab] or page.byId[Pages.first(id)]
    return key.view and key.view(panel) or Pages.later(page, key)
end

function Pages.goBack(panel)
    local page = Pages[panel.page]
    return page.goBack ~= nil and page.goBack(panel)
end

function Pages.wheel(panel, del)
    local page = Pages[panel.page]
    if page.wheel then page.wheel(panel, del) else panel.scroll = panel.scroll + del end
end

local MORE_H = 30

local function scrolled(panel, count, fits, x, bottom, w)
    panel.scroll = H.clamp(panel.scroll, 0, math.max(0, count - fits))
    local below = count - fits - panel.scroll
    if count > fits then Glass.text(panel, "body", 21, H.text(below > 0 and "MoreBelow" or "EndOfList", tostring(below)), x + w / 2, bottom - MORE_H + 2, C.sub, "middle") end
    return panel.scroll
end

function Pages.drawLines(title, lines, empty)
    return function(panel, x, y, w, h)
        Glass.text(panel, "head", 25, title, x, y - 4, C.high)
        y, h = y + 38, h - 38
        if #lines == 0 then
            Glass.paragraph(panel, "body", 25, empty, x, y + 8, w, C.sub)
            return
        end
        local step = H.clamp((h - 4) / #lines, LEAST_LINE, MOST_LINE)
        local size, high = step - 12, step - 6
        local fits = #lines * step <= h and #lines or math.floor((h - MORE_H) / step)
        local from = scrolled(panel, #lines, fits, x, y + h, w)
        for i = 1, fits do
            local line, top = lines[from + i], y + (i - 1) * step
            Glass.rect(panel, x, top, w, high, C.panel, 0.75)
            Glass.rect(panel, x, top, 5, high, line.ink or C.line)
            local left = x + 16
            if line.icon then
                Glass.icon(panel, line.icon, left + size / 2, top + high / 2, size * 0.72, line.ink or C.ink)
                left = left + size + 10
            end
            local right = line.right and Glass.width(panel, "head", 23, line.right) + 30 or 14
            if line.right then Glass.text(panel, "head", 23, line.right, x + w - 14, top + high / 2 - 17, line.ink or C.sub, "right") end
            Glass.text(panel, "body", 25, line.left, left, top + high / 2 - 15, line.leftInk or C.ink, nil, x + w - right - left)
        end
    end
end

local CARD_LEAST, CARD_MOST = 124, 196

local function drawCompass(panel, cx, cy, radius, dx, dy)
    Glass.disc(panel, cx, cy, radius, C.print)
    Glass.disc(panel, cx, cy, radius - 4, C.back)
    for i = 0, 7 do
        local angle, from = math.rad(i * 45), i % 2 == 0 and radius - 17 or radius - 11
        Glass.line(panel, cx + math.sin(angle) * from, cy - math.cos(angle) * from, cx + math.sin(angle) * (radius - 6), cy - math.cos(angle) * (radius - 6), 2, i == 0 and C.bad or C.sub)
    end
    local far = math.max(1, math.sqrt(dx * dx + dy * dy))
    local ax, ay, reach = dx / far, dy / far, radius - 20
    local tipX, tipY, backX, backY = cx + ax * reach, cy + ay * reach, cx - ax * reach * 0.7, cy - ay * reach * 0.7
    Glass.line(panel, backX, backY, tipX, tipY, 6, C.high)
    for _, side in ipairs({ 1, -1 }) do Glass.line(panel, tipX, tipY, tipX - ax * 16 - ay * 12 * side, tipY - ay * 16 + ax * 12 * side, 6, C.high) end
    Glass.disc(panel, cx, cy, 5, C.ink)
end

function Pages.drawCrew(panel, x, y, w, h)
    local crew = Me.crew(panel.player)
    if #crew == 0 then
        Glass.icon(panel, "crew", x + w / 2, y + h * 0.32, 130, C.line)
        Glass.centered(panel, "body", 25, H.text("CrewNone"), x + w / 2, y + h * 0.5, w * 0.8, C.sub)
        return
    end
    local step = H.clamp(h / #crew, CARD_LEAST, CARD_MOST)
    local fits = #crew * step <= h and #crew or math.floor((h - MORE_H) / step)
    local from = scrolled(panel, #crew, fits, x, y + h, w)
    for i = 1, fits do
        local other, top, high = crew[from + i], y + (i - 1) * step, step - 12
        Glass.paper(panel, x, top, w, high)
        Glass.rect(panel, x, top, w, 30, other.isDead and C.bad or C.print)
        Glass.text(panel, "head", 18, H.text("CrewCard"), x + 14, top + 1, C.paper)
        local photo = high - 46
        Glass.rect(panel, x + 14, top + 38, photo * 0.86, photo, C.panel)
        Glass.icon(panel, other.isDead and "danger" or "page-home", x + 14 + photo * 0.43, top + 38 + photo * 0.54, photo * 0.74, C.sub)
        local left, radius = x + 32 + photo * 0.86, math.min(66, (high - 40) / 2)
        local room = x + w - radius * 2 - 34 - left
        local dx, dy = other.x - panel.player:getX(), other.y - panel.player:getY()
        Glass.text(panel, "typed", 30, other.name, left, top + 40, C.print, nil, room)
        Glass.text(panel, "body", 25, H.text("Away", H.miles(other.far), H.direction(dx, dy)):upper(), left, top + 78, C.pen, nil, room)
        Glass.text(panel, "hand", 30, H.text(other.isDead and "CrewDead" or other.isAsleep and "CrewAsleep" or "OnAirShort"), left, top + high - 46, other.isDead and C.bad or C.pen, nil, room)
        drawCompass(panel, x + w - radius - 16, top + 30 + (high - 30) / 2, radius, dx, dy)
    end
end

local PAD_LINE, PAD_MARGIN = 46, 62

function Pages.drawPadPaper(panel, x, y, w, h, line, margin)
    Glass.paper(panel, x, y, w, h)
    for top = y + line, y + h - 4, line do Glass.rect(panel, x, top, w, 1.5, C.cool, 0.6) end
    Glass.rect(panel, x + margin - 12, y, 2, h, C.bad, 0.6)
end

function Pages.drawPad(title, lines, empty)
    return function(panel, x, y, w, h)
        Pages.drawPadPaper(panel, x, y, w, h, PAD_LINE, PAD_MARGIN)
        Glass.text(panel, "hand", 30, title, x + PAD_MARGIN, y + 2, C.bad, nil, w - PAD_MARGIN - 14)
        for i, line in ipairs(lines) do
            local top = y + i * PAD_LINE
            if top + PAD_LINE > y + h then break end
            Glass.icon(panel, line.icon, x + 26, top + PAD_LINE / 2 + 2, 30, C.print)
            local width = line.right and Glass.width(panel, "hand", 25, line.right) + 24 or 0
            if line.right then Glass.text(panel, "hand", 25, line.right, x + w - 16, top + 6, line.ink == C.bad and C.bad or C.pen, "right") end
            Glass.text(panel, "hand", 25, line.left, x + PAD_MARGIN, top + 6, C.pen, nil, w - PAD_MARGIN - 16 - width)
        end
        if #lines == 0 then Glass.text(panel, "hand", 25, empty, x + PAD_MARGIN, y + PAD_LINE + 6, C.pen, nil, w - PAD_MARGIN - 16) end
    end
end

function Pages.shareInk(share)
    return share < 0.25 and C.bad or share < 0.5 and C.high or C.good
end
