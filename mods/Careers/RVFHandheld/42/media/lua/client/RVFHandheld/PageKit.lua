require "RVFHandheld/Glass"
require "RVFHandheld/Me"
require "RVFHandheld/Work"

local H = RVFHandheld
local Glass = H.Glass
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
    local key = page.byId[tab]
    return key.view and key.view(panel) or Pages.later(page, key)
end

function Pages.goBack(panel)
    local page = Pages[panel.page]
    return page.goBack ~= nil and page.goBack(panel)
end

function Pages.wheel(panel, del)
    local page = Pages[panel.page]
    if page.wheel then page.wheel(panel, del) end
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
        for i, line in ipairs(lines) do
            local top = y + (i - 1) * step
            if top + high > y + h then break end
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

function Pages.shareInk(share)
    return share < 0.25 and C.bad or share < 0.5 and C.high or C.good
end
