require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Settings"
require "RVFUI/InventoryDraw"
require "RVFUI/ItemCard"

local UI = RVFUI
local Float, Draw, Card = UI.Float, UI.InventoryDraw, UI.ItemCard
local px, text, textRight, high = Draw.px, Draw.text, Draw.textRight, Draw.high
if UI.Inventory then return end

local Inv = { epoch = 0, tipHeights = {} }
UI.Inventory = Inv

local FILE = "RVFUI_inventory.txt"
local LEFT = { "head", "eyes", "face", "neck", "outer", "jacket", "vest", "top", "tee", "tank" }
local RIGHT = { "back", "bag", "belt", "hands", "wrist", "armor", "under", "legs", "socks", "feet", "other" }
local LAYOUTS = { { "new", "RVF" }, { "plain", "Interface" } }
local VIEWS = { { "tiles", "Tiles" }, { "rows", "Compact list" } }
local GEAR_SHARE = 0.31
local SLOT = 62
local HAND_H = 56
local COVER_H = 62
local CARD_H = 196
local GAP = 6
local FLASH_MS, HEAD_FLASH_MS = 450, 900
local JOB_LOOK = 24
local WHITE, BLACK = { r = 1, g = 1, b = 1 }, { r = 0, g = 0, b = 0 }
local JOB = { r = 0.2, g = 0.4, b = 1 }
local PANEL = { r = 0.085, g = 0.09, b = 0.098 }
local LAMP = { r = 0.95, g = 0.82, b = 0.62 }

function Inv.defaults() return { layout = "new", view = "tiles", proximity = false } end

Inv.settings = Inv.defaults()

local function known(choices, id)
    for _, one in ipairs(choices) do if one[1] == id then return id end end
end

function Inv.encode(s)
    return { "layout=" .. s.layout, "view=" .. s.view, "proximity=" .. (s.proximity and "1" or "0") }
end

function Inv.decode(lines)
    local s, kv = Inv.defaults(), Float.pairsOf(lines)
    s.layout = known(LAYOUTS, kv.layout) or s.layout
    s.view = known(VIEWS, kv.view) or s.view
    s.proximity = kv.proximity == "1"
    return s
end

local function save() Float.writeLines(FILE, Inv.encode(Inv.settings)) end

function Inv.active() return Inv.installed == true and Inv.broken == nil and Inv.settings.layout == "new" end

local function rowsOnly() return Inv.settings.view == "rows" end

local VPUI, Tab, Panel, Model, Gear, VTheme, C

function Inv.relayout()
    local screen = VPUI and VPUI.Hub.screen()
    if not screen then return end
    Inv.item = nil
    screen:layoutAll()
    local tab = screen:active()
    if tab and getmetatable(tab) == Tab then tab:rebuild(true) end
end

function Inv.set(key, value)
    if Inv.settings[key] == value then return end
    Inv.settings[key] = value
    Float.saveSoon(save)
    UI.guard("inventory switch", Inv.relayout)
end

-- An error in our arranging puts Interface's own inventory back for the rest of this session
local function arrange(what, fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then return result end
    Inv.broken = what
    UI.log("inventory " .. what .. " failed, back to Interface's own layout: " .. tostring(result))
end

local odd = {}

local function drawn(key, fn, ...)
    if odd[key] then return false end
    local ok, result = pcall(fn, ...)
    if ok then return true end
    odd[key] = true
    UI.log("inventory drawing of " .. key .. " failed: " .. tostring(result))
    return false
end

local function isRead(item, player)
    if item:IsLiterature() and ISInventoryPane.isLiteratureRead(ISInventoryPane, player, item) then return true end
    return item:hasBeenSeen(player) or item:hasBeenHeard(player) or player:hasReadMap(item)
end

local function lookOf(row, room, player)
    local look = row.rvfLook
    if look and look.room == room and look.epoch == Inv.epoch then return look end
    local item = row.first
    local chip = Draw.chipOf(item)
    look = { room = room, epoch = Inv.epoch, strip = chip and Draw.STRIPS[chip.id], read = isRead(item, player), weight = Draw.kilos(row.weight) }
    look.names = Draw.lines(row.name or item:getDisplayName(), UIFont.Medium, room, 2)
    row.rvfLook = look
    return look
end

local function rounds(item)
    local most = item:getMaxAmmo()
    if most and most > 0 then return item:getCurrentAmmoCount() .. " / " .. most end
end

local function detail(row, look)
    local parts = { rounds(row.first) }
    if #row.items > 1 then parts[#parts + 1] = "x" .. #row.items end
    parts[#parts + 1] = look.weight
    return table.concat(parts, "   ")
end

local function drawJob(ui, tab, row, x, y, w, h)
    if tab.frame and not tab.frame.transferBusy then return end
    local job = 0
    for i = 1, math.min(#row.items, JOB_LOOK) do job = math.max(job, row.items[i]:getJobDelta()) end
    if job > 0 then ui:drawRect(x, y, math.floor(w * math.min(job, 1)), h, 0.3, JOB.r, JOB.g, JOB.b) end
end

local function drawStrip(ui, strip, x, y, w, h, a)
    if not strip then return end
    Draw.art(ui, "fade_right", x, y, w, h, a, strip)
    ui:drawRect(x, y, px(2), h, 0.9, strip.r, strip.g, strip.b)
end

local function mark(row) return row.equipped and "E" or row.hotbar and "H" or nil end

local function drawLine(ui, tab, row, x, y, w, h)
    local small, medium = UIFont.Small, UIFont.Medium
    local item, fill = row.first, Model.barOf(row.first)
    local tx, right = x + px(40), x + w - px(8)
    local look = lookOf(row, w - px(40) - px(250), tab:player())
    local smallY = y + math.floor((h - high(small)) / 2)
    drawStrip(ui, look.strip, x, y, px(120), h, 0.22)
    drawJob(ui, tab, row, x, y, w, h)
    ui:drawItemIcon(item, x + px(10), y + math.floor((h - 32) / 2), 1, 32, 32)
    if look.read then Draw.tick(ui, x + px(8), y + h - px(12), px(10)) end
    text(ui, Draw.fit(row.name or item:getDisplayName(), look.room, medium), tx, y + math.floor((h - high(medium)) / 2), row.equipped and C.accent or C.text, medium)
    textRight(ui, look.weight, right, smallY, C.dim, small)
    if fill then Draw.bar(ui, right - px(112), y + math.floor(h / 2) - px(1), px(50), px(3), fill) end
    local count = rounds(item)
    if #row.items > 1 then count = (count and count .. "   " or "") .. "x" .. #row.items end
    if count then textRight(ui, count, right - px(124), smallY, C.accent, small) end
    local at = right - px(216)
    if row.favorite then
        Draw.star(ui, at, smallY + px(2), px(11))
        at = at - px(14)
    end
    if mark(row) then text(ui, mark(row), at, smallY, C.accent, small) end
end

local function drawTile(ui, tab, row, x, y, w, h)
    local small, medium = UIFont.Small, UIFont.Medium
    local item, icon = row.first, math.min(64, h - px(8))
    local tx = x + px(16) + icon
    local look = lookOf(row, x + w - px(8) - tx, tab:player())
    ui:drawRect(x, y, w, h, 0.045, 1, 1, 1)
    drawStrip(ui, look.strip, x, y, math.floor(w * 0.5), h, 0.20)
    drawJob(ui, tab, row, x, y, w, h)
    local iconY = y + math.floor((h - icon) / 2)
    ui:drawItemIcon(item, x + px(9), iconY, 1, icon, icon)
    if look.read then Draw.tick(ui, x + px(9), iconY + icon - px(10), px(10)) end
    local nameH = high(medium)
    local top = y + math.floor((h - nameH * #look.names - high(small)) / 2) - px(1)
    for i, line in ipairs(look.names) do text(ui, line, tx, top + (i - 1) * nameH, row.equipped and C.accent or C.text, medium) end
    text(ui, detail(row, look), tx, top + #look.names * nameH, C.dim, small)
    local at = x + w - px(4)
    if row.favorite then
        at = at - px(12)
        Draw.star(ui, at, y + px(3), px(12))
    end
    if mark(row) then textRight(ui, mark(row), at - px(3), y + px(2), C.accent, small) end
    local fill = Model.barOf(item)
    if fill and fill < 0.995 then Draw.bar(ui, x + px(3), y + h - px(3), w - px(3), px(3), fill) end
end

local function drawHeader(ui, row, x, y, w, h)
    local medium, small = UIFont.Medium, UIFont.Small
    local tx = x + px(8) + (row.depth or 0) * px(14)
    ui:drawRect(x, y, w, h, 0.05, 1, 1, 1)
    if row.focused then Draw.art(ui, "fade_right", x, y, w, h, 0.16, C.accent) end
    local since = row.flashAt and VPUI.Util.now() - row.flashAt
    if since and since < HEAD_FLASH_MS then ui:drawRect(x, y, w, h, 0.3 * (1 - since / HEAD_FLASH_MS), C.accent.r, C.accent.g, C.accent.b) end
    if row.icon then ui:drawTextureScaledAspect(row.icon, tx, y + px(5), h - px(10), h - px(10), 1, 1, 1, 1) end
    local title = row.title .. (row.matches and "  (" .. row.matches .. ")" or "") .. (row.collapsed and "  +" or "")
    local room = row.used and Draw.wide(small, "000.0 / 000 kg") + px(16) or px(8)
    text(ui, Draw.fit(title, x + w - room - tx - h, medium), tx + h, y + math.floor((h - high(medium)) / 2), row.focused and C.accent or C.text, medium)
    if not row.used then return end
    local capacity = tonumber(row.capacity) or 0
    textRight(ui, string.format("%.1f / %s kg", row.used, tostring(row.capacity)), x + w - px(8), y + math.floor((h - high(small)) / 2) - px(2),
        row.used > capacity and C.danger or C.dim, small)
    local share = capacity > 0 and math.min(1, row.used / capacity) or 1
    local fill = share >= 1 and C.danger or C.accent
    ui:drawRect(x, y + h - px(2), w, px(2), 0.12, 1, 1, 1)
    ui:drawRect(x, y + h - px(2), math.floor(w * share), px(2), 0.8, fill.r, fill.g, fill.b)
end

function Inv.rects(list)
    local out, one = {}, rowsOnly()
    local gap, head, tile = px(one and 2 or GAP), px(34), px(one and 30 or 58)
    local room = list.w - px(8)
    local cols = one and 1 or math.max(1, math.floor((room + gap) / (px(210) + gap)))
    local wide = math.floor((room - gap * (cols - 1)) / cols)
    local y, col = 0, 0
    for i, row in ipairs(list.rows) do
        if row.kind == "header" then
            if col > 0 then y, col = y + tile + gap, 0 end
            if i > 1 then y = y + px(8) end
            out[i] = { x = 0, y = y, w = room, h = head }
            y = y + head + gap
        else
            out[i] = { x = col * (wide + gap), y = y, w = wide, h = tile }
            col = col + 1
            if col >= cols then y, col = y + tile + gap, 0 end
        end
    end
    if col > 0 then y = y + tile + gap end
    list.rects, list.content = out, y
end

local function dress(tab)
    for _, list in pairs(tab.lists) do
        if not list.rvfDressed then
            list.rvfDressed = true
            local spec, rects = list.spec, list.computeRects
            local slot = spec.stackExpandWrapped and "innerDrawTile" or "drawTile"
            local tile, header = spec[slot], spec.drawRow
            list.computeRects = function(self)
                if Inv.active() then return Inv.rects(self) end
                return rects(self)
            end
            spec[slot] = function(ui, row, x, y, w, h, state)
                local ours = Inv.active() and row.first
                if ours and drawn(row.first:getFullType(), rowsOnly() and drawLine or drawTile, ui, tab, row, x, y, w, h) then return end
                if tile then tile(ui, row, x, y, w, h, state) end
            end
            spec.drawRow = function(ui, row, x, y, w, h, state)
                if Inv.active() and row.kind == "header" and drawn("header", drawHeader, ui, row, x, y, w, h) then return end
                header(ui, row, x, y, w, h, state)
            end
        end
    end
end

local function columnsOf(cells)
    local bySlot, left, right = {}, {}, {}
    for _, cell in ipairs(cells) do if cell.kind == "wear" then bySlot[cell.slot] = cell end end
    local function take(ids, into)
        for _, id in ipairs(ids) do
            into[#into + 1] = bySlot[id]
            bySlot[id] = nil
        end
    end
    take(LEFT, left)
    take(RIGHT, right)
    for _, cell in ipairs(cells) do
        if cell.kind == "wear" and bySlot[cell.slot] then
            local shorter = #left <= #right and left or right
            shorter[#shorter + 1] = cell
        end
    end
    return left, right
end

function Inv.placeSlots(panel)
    local gap, handH = px(GAP), px(HAND_H)
    local foot = px(COVER_H) + handH + px(58) + gap * 3
    local left, right = columnsOf(panel.cells)
    local size = math.min(px(SLOT), math.floor((panel.h - foot) / math.max(11, #left, #right)) - gap)
    local function column(list, x)
        for i, cell in ipairs(list) do cell.x, cell.y, cell.w, cell.h = x, panel.y + (i - 1) * (size + gap), size, size end
    end
    column(left, panel.x)
    column(right, panel.x + panel.w - size)
    panel.coverY = panel.y + panel.h - foot + gap
    local handY = panel.coverY + handH + gap
    local half = math.floor((panel.w - gap) / 2)
    local attach = {}
    for _, cell in ipairs(panel.cells) do
        if cell.kind == "attach" then attach[#attach + 1] = cell end
        if cell.kind == "hand" then cell.x, cell.y, cell.w, cell.h = panel.x + (cell.hand == "primary" and 0 or half + gap), handY, half, handH end
    end
    local side = math.min(px(56), math.floor((panel.w + gap) / math.max(1, #attach)) - gap)
    panel.attachX, panel.attachY = panel.x + math.floor((panel.w - #attach * (side + gap) + gap) / 2), handY + handH + gap
    for i, cell in ipairs(attach) do cell.x, cell.y, cell.w, cell.h = panel.attachX + (i - 1) * (side + gap), panel.attachY, side, side end
    panel.modelRect = { x = panel.x + size + gap, y = panel.y, w = panel.w - (size + gap) * 2, h = panel.h - foot }
    panel.slotsBottom, panel.slotsRect = panel.y, nil
end

local function placeModel(tab)
    local model, r = tab.model, tab.gear.modelRect
    if not model or not r then return end
    local w = math.min(r.w, math.floor(r.h / 2))
    model:setX(r.x + math.floor((r.w - w) / 2))
    model:setY(r.y + math.floor((r.h - w * 2) / 2))
    model:setWidth(w)
    model:setHeight(w * 2)
end

local function over(r, x, y) return x >= r.x and y >= r.y and x < r.x + r.w and y < r.y + r.h end

local function drawCellFrame(panel, ui, cell, hover, dragItem)
    if dragItem and panel:accepts(cell, dragItem) then
        Draw.edge(ui, cell, hover and 1 or 0.6, C.accent)
    elseif dragItem and hover then
        Draw.edge(ui, cell, 0.7, C.danger)
    elseif not dragItem and panel.selected == cell.key then
        Draw.edge(ui, cell, 0.8, C.accent)
    else
        Draw.edge(ui, cell, hover and 0.3 or 0.12, WHITE)
    end
    local since = panel.flashAt[cell.key] and VPUI.Util.now() - panel.flashAt[cell.key]
    if since and since < FLASH_MS then ui:drawRect(cell.x, cell.y, cell.w, cell.h, 0.35 * (1 - since / FLASH_MS), C.accent.r, C.accent.g, C.accent.b) end
end

local function drawHand(panel, ui, cell, mx, my, dragItem)
    local item, hover = panel:shown(cell), over(cell, mx, my)
    local small, medium = UIFont.Small, UIFont.Medium
    local x, y = cell.x + px(10), cell.y + px(5)
    Draw.round(ui, cell.x, cell.y, cell.w, cell.h, (item or hover) and 0.85 or 0.5, C.panelHi)
    drawCellFrame(panel, ui, cell, hover, dragItem)
    text(ui, cell.label, x, y, C.dim, small)
    y = y + high(small)
    if not item then return text(ui, cell.twoHanded and VPUI.Text.gearTwoHanded or VPUI.Text.invEmpty, x, y, C.off, medium) end
    local icon = math.min(64, cell.h - px(10))
    ui:drawItemIcon(item, cell.x + cell.w - icon - px(8), cell.y + px(4), 1, icon, icon)
    text(ui, Draw.fit(item:getDisplayName(), cell.w - icon - px(28), medium), x, y, C.text, medium)
    local fill = Model.barOf(item)
    if fill then Draw.bar(ui, cell.x + px(4), cell.y + cell.h - px(4), cell.w - px(8), px(3), fill) end
end

local function drawEmptyAttach(panel, ui, cell, mx, my, dragItem)
    local small, hover = UIFont.Small, over(cell, mx, my)
    ui:drawRect(cell.x, cell.y, cell.w, cell.h, hover and 0.7 or 0.4, C.panel.r, C.panel.g, C.panel.b)
    drawCellFrame(panel, ui, cell, hover, dragItem)
    local parts, lineH = Draw.lines(cell.label, small, cell.w - px(4), 3), high(small)
    for i, one in ipairs(parts) do
        text(ui, one, cell.x + math.floor((cell.w - Draw.wide(small, one)) / 2), cell.y + math.floor((cell.h - lineH * #parts) / 2) + (i - 1) * lineH, hover and C.text or C.off, small)
    end
    if cell.number then text(ui, cell.number, cell.x + px(2), cell.y, C.off, small) end
end

local function drawCover(panel, ui)
    local sum, small, medium = panel.summary, UIFont.Small, UIFont.Medium
    if not sum then return end
    local w = math.floor(panel.w / 4)
    for i, part in ipairs({ { "Bite", sum.bite }, { "Scratch", sum.scratch }, { "Bullet", sum.bullet }, { "Worn" } }) do
        local x, y = panel.x + (i - 1) * w + px(4), panel.coverY
        text(ui, part[1], x, y, C.dim, small)
        text(ui, part[2] and math.floor(part[2] + 0.5) .. "%" or string.format("%.1f kg", sum.weight), x, y + high(small), C.text, medium)
        if part[2] then Draw.bar(ui, x, y + high(small) + high(medium), w - px(16), px(3), part[2] / 100) end
    end
end

local function drawGear(panel, ui, mx, my, dragItem, plainCell)
    local small, r = UIFont.Small, panel.modelRect
    for _, cell in ipairs(panel.cells) do
        local item = panel:shown(cell)
        local own = cell.kind == "hand" and drawHand or cell.kind == "attach" and not item and not Gear.placeholder(cell) and drawEmptyAttach
        if not own or not drawn("slot " .. cell.key, own, panel, ui, cell, mx, my, dragItem) then plainCell(panel, ui, cell, mx, my, dragItem) end
    end
    drawCover(panel, ui)
    if dragItem and r and panel:onModel(mx, my) then
        local hint = VPUI.Text.gearDropOnModel
        text(ui, hint, r.x + math.floor((r.w - Draw.wide(small, hint)) / 2), r.y + px(2), C.accent, small)
    end
    if (panel.attachCount or 0) == 0 and panel.attachY then
        local none = VPUI.Text.gearNoAttach
        text(ui, none, panel.x + math.floor((panel.w - Draw.wide(small, none)) / 2), panel.attachY, C.off, small)
    end
end

function Inv.layout(tab, x, y, w, h)
    Draw.measure()
    local gap, pad, col = px(18), px(10), tab.cols
    for _, c in pairs(col) do c.y = c.y + px(8) end
    local gearW = math.floor(w * GEAR_SHARE)
    local lootW = math.floor((w - gearW - gap * 2) / 2)
    local youW = w - lootW - gearW - gap * 2
    local youX, lootX = x + gearW + gap, x + gearW + gap + youW + gap
    local listY, top = col.loot.y + high(UIFont.Medium) + px(14), col.loot.y - px(8)
    local bottom = y + h - (VPUI.Settings.get("compactUI") == true and px(4) or high(UIFont.Small) + px(16))
    col.equip.x, col.equip.w = x + pad, gearW - pad * 2
    col.player.x, col.player.w = youX + pad, youW - pad * 2
    col.loot.x, col.loot.w = lootX + pad, lootW - pad * 2
    local card = math.max(px(150), math.min(px(CARD_H), math.floor(h * 0.24)))
    local listBottom = bottom - card - px(12)
    tab.rvf = {
        loot = { x = lootX, y = top, w = lootW, h = listBottom - top },
        gear = { x = x, y = top, w = gearW, h = bottom - top },
        you = { x = youX, y = top, w = youW, h = listBottom - top },
        card = { x = youX, y = bottom - card, w = youW + gap + lootW, h = card },
    }
    tab.gear.slotsArea = { x = col.player.x, y = listY, w = col.player.w }
    tab.gear:layout(col.equip.x, top + px(12), col.equip.w, bottom - top - px(22))
    tab:placeModel()
    local take, store = tab.buttons.takeAll, tab.buttons.storeAll
    tab.lists.loot:layout(col.loot.x, listY, col.loot.w, listBottom - listY - take.h - px(16))
    tab:placeYouList()
    take:layout(col.loot.x, listBottom - take.h - px(8))
    store:layout(take.x + take.w + px(8), take.y)
end

local function placeYouList(tab)
    local col = tab.cols.player
    local top = col.y + high(UIFont.Medium) + px(14)
    tab.lists.player:layout(col.x, top, col.w, tab.rvf.card.y - px(20) - top)
end

local function placeButtons(tab, x, y, w)
    if not tab.buttons.rvfLayout then
        local Button = VPUI.UI.Region.Button
        tab.buttons.rvfLayout = Button.new({ onClick = function() Inv.set("layout", Inv.settings.layout == "new" and "plain" or "new") end })
        tab.buttons.rvfView = Button.new({ onClick = function() Inv.set("view", rowsOnly() and "tiles" or "rows") end })
    end
    local layout, view, user = tab.buttons.rvfLayout, tab.buttons.rvfView, tab.buttons.userPanel
    layout.label = Inv.settings.layout == "new" and "Plain layout" or "RVF layout"
    view.label = rowsOnly() and "Tiles" or "Compact list"
    local from = tab.sortButton.x + tab.sortButton.w
    for _, b in ipairs(tab.chipButtons) do from = math.max(from, b.x + b.w) end
    local right, h = x + w, tab.sortButton.h
    if user and user.visible ~= false and user.w > 0 then right = user.x - VTheme.px(12) end
    local function place(b, wanted)
        local bw = b:preferredWidth()
        b.visible = wanted and right - bw > from + VTheme.px(12)
        b:layout(right - bw, y, b.visible and bw or 0, b.visible and h or 0)
        if b.visible then right = right - bw - VTheme.px(4) end
    end
    place(layout, Inv.broken == nil)
    place(view, Inv.active())
end

local function drawCarry(tab, ui)
    local r, player = tab.rvf.you, tab:player()
    if not player then return end
    local share = player:getInventory():getCapacityWeight() / math.max(0.1, player:getMaxWeight())
    local c = share > 1 and C.danger or share > 0.8 and C.accent or C.good
    Draw.bar(ui, r.x + px(10), tab.cols.player.y + high(UIFont.Medium) + px(4), r.w - px(20), px(4), share, c)
end

local function backdrop(screen, tab)
    screen:drawRect(0, 0, screen.width, screen.height, 0.62, 0.03, 0.032, 0.036)
    Draw.art(screen, "edge", 0, 0, screen.width, screen.height, 0.8, BLACK)
    for _, r in ipairs({ tab.rvf.loot, tab.rvf.you }) do
        Draw.round(screen, r.x, r.y, r.w, r.h, 0.75, PANEL)
        Draw.art(screen, "fade_down", r.x + px(6), r.y + 1, r.w - px(12), px(120), 0.05, WHITE)
        screen:drawRect(r.x + px(8), r.y, r.w - px(16), 1, 0.16, 1, 1, 1)
    end
    local mid, model = tab.rvf.gear, tab.model
    local size = math.floor(mid.h * 1.05)
    Draw.art(screen, "glow", mid.x + (mid.w - size) / 2, mid.y + mid.h * 0.40 - size / 2, size, size, 0.30, LAMP)
    if model then Draw.art(screen, "glow", mid.x + mid.w * 0.16, model.y + model.height - px(52), mid.w * 0.68, px(84), 0.85, BLACK) end
end

-- Placed by its top: tooltip mods add lines after the game measured it, and with a bottom anchor the frame and the text part
local function dockTooltip(tab)
    local tip, card = tab.tooltip, tab.rvf.card
    local kind = tip.item:getFullType()
    if tip.height > 0 then Inv.tipHeights[kind] = tip.height end
    local w, h = math.max(tip.width, px(300)), Inv.tipHeights[kind] or card.h - px(16)
    local x, y = card.x + card.w - w - px(10), math.max(0, card.y + card.h - px(8) - h)
    local mx, my = tab.screen:getMouseX(), tab.screen:getMouseY()
    if over({ x = x, y = y, w = w, h = h }, mx, my) then x = tab.rvf.loot.x - w - px(18) end
    y = Inv.belowLines(x, y, h, Card.linesEnd, tab.screen.height)
    tip.followMouse = false
    tip:setX(x)
    tip:setY(y)
    tip.backgroundColor.a = 0.97
    tip.borderColor.a = 0.25
end

-- A text box too wide to stand beside the card's numbers hangs below them, as far as the screen allows
function Inv.belowLines(x, y, h, lines, bottom)
    if not lines or x >= lines.x or y >= lines.y + px(6) then return y end
    return math.max(y, math.min(lines.y + px(6), bottom - h))
end

local function isProximity(entry)
    return entry.container:getType() == "proxInv" or string.find(tostring(entry.title), "Proximity", 1, true) ~= nil
end

function Inv.withoutHidden(worn)
    local shown = {}
    for slot, items in pairs(worn) do
        for _, item in ipairs(items) do
            if not item:isHidden() then
                shown[slot] = shown[slot] or {}
                table.insert(shown[slot], item)
            end
        end
    end
    return shown
end

local function wrapGear()
    local worn = Gear.worn
    function Gear.worn(player) return Inv.withoutHidden(worn(player)) end
    local refresh, cell, draw = Panel.refresh, Panel.drawCell, Panel.draw
    function Panel:refresh(player)
        refresh(self, player)
        if Inv.active() and self.w > 0 and player then arrange("slots", Inv.placeSlots, self) end
    end
    function Panel:draw(ui, mx, my, dragItem)
        if not Inv.active() or not self.coverY then return draw(self, ui, mx, my, dragItem) end
        arrange("gear", drawGear, self, ui, mx, my, dragItem, cell)
    end
end

local function wrapLists()
    local loot, rebuild = Model.lootContainers, Tab.rebuild
    local listing = false
    function Tab:rebuild(refresh)
        listing = true
        Inv.epoch = Inv.epoch + 1
        rebuild(self, refresh)
        listing = false
    end
    function Model.lootContainers(player, refresh)
        local found = loot(player, refresh)
        if not listing or not Inv.active() or Inv.settings.proximity then return found end
        local out = {}
        for _, entry in ipairs(found) do if not isProximity(entry) then out[#out + 1] = entry end end
        return #out > 0 and out or found
    end
end

local function wrapPlaces()
    local layout, model, list = Tab.layout, Tab.placeModel, Tab.placeYouList
    function Tab:layout(x, y, w, h)
        layout(self, x, y, w, h)
        UI.guard("inventory lists", dress, self)
        if Inv.active() then
            arrange("layout", Inv.layout, self, x, y, w, h)
            if Inv.broken then layout(self, x, y, w, h) end
        else
            self.rvf = nil
        end
        UI.guard("inventory buttons", placeButtons, self, x, y, w)
    end
    function Tab:placeModel()
        if Inv.active() and self.rvf then return arrange("figure", placeModel, self) end
        return model(self)
    end
    function Tab:placeYouList()
        if Inv.active() and self.rvf then return arrange("list", placeYouList, self) end
        return list(self)
    end
end

local function wrapDrawing()
    local render, tooltip, open = Tab.render, Tab.updateTooltip, Tab.open
    local VPScreen = VPUI.UI.VPScreen
    local prerender = VPScreen.prerender
    function Tab:open(args)
        Inv.item = nil
        return open(self, args)
    end
    function Tab:render(ui, mx, my)
        if not Inv.active() or not self.rvf then return render(self, ui, mx, my) end
        local _, row = self:rowUnder(mx, my)
        if row and row.first then Inv.item = row.first end
        local foot = self.footY
        if row and row.first then self.footY = ui.height + px(40) end
        arrange("carried weight", drawCarry, self, ui)
        render(self, ui, mx, my)
        self.footY = foot
        if self.rvf then arrange("item card", Card.draw, ui, self.rvf.card, Inv.item, self.gear, self:player()) end
    end
    function Tab:updateTooltip(now)
        tooltip(self, now)
        if self.tooltip and self.rvf and Inv.active() then arrange("tooltip", dockTooltip, self) end
    end
    function VPScreen:prerender()
        prerender(self)
        local tab = self.activeId == "inventory" and self:active()
        if tab and tab.rvf and Inv.active() then arrange("backdrop", backdrop, self, tab) end
    end
end

-- Interface lets go of the drag before it asks whether the tile under it is a magazine for those rounds
local function wrapDropping()
    local drop = Tab.drop
    function Tab:drop(x, y, payload)
        local screen = self.screen
        if not screen or screen.drag then return drop(self, x, y, payload) end
        screen.drag = payload
        local ok, err = pcall(drop, self, x, y, payload)
        screen.drag = nil
        if not ok then error(err) end
    end
end

local function present(owner, names)
    for _, name in ipairs(names) do if type(owner[name]) ~= "function" then return false end end
    return true
end

local function fits()
    local screens, ui, inventory = VPUI.Screens, VPUI.UI, VPUI.Inventory
    if not (screens and ui and inventory and VPUI.Hub and VPUI.Text and VPUI.Util and screens.Inventory and screens.GearPanel and ui.VPScreen and ui.Region) then return false end
    return present(screens.Inventory, { "layout", "placeModel", "placeYouList", "rebuild", "render", "rowUnder", "updateTooltip", "open", "player", "drop" })
        and present(screens.GearPanel, { "refresh", "draw", "drawCell", "shown", "accepts", "onModel", "layout" })
        and present(inventory.Model, { "lootContainers", "barOf" }) and present(inventory.Gear, { "placeholder", "slotForItem", "worn" })
        and present(inventory.Filter, { "category" }) and present(ui.VPScreen, { "prerender", "layoutAll", "active" }) and present(VPUI.Hub, { "screen", "isOpen" })
end

function Inv.install()
    VPUI = ViewpointUI
    if Inv.installed or not VPUI then return end
    if not fits() then return UI.log("this Interface version is laid out differently, so its inventory stays as it is") end
    Tab, Panel, Model, Gear = VPUI.Screens.Inventory, VPUI.Screens.GearPanel, VPUI.Inventory.Model, VPUI.Inventory.Gear
    VTheme = VPUI.UI.Theme
    C = VTheme.color
    Inv.settings = Inv.decode(Float.readLines(FILE))
    wrapGear()
    wrapLists()
    wrapPlaces()
    wrapDrawing()
    wrapDropping()
    Inv.installed = true
    Inv.relayout()
end

local function putBack()
    if not Inv.broken or Inv.wasBroken then return end
    Inv.wasBroken = true
    UI.guard("inventory fallback", Inv.relayout)
end

Inv.PAGE = { id = "inventory", title = "Inventory", order = 60, resetLabel = "Reset the inventory",
    note = "The buttons at the top right of the inventory switch the layout and the compact list too.",
    why = "Viewpoint - Interface is not on.", enabled = function() return Inv.installed == true end,
    reset = function()
        Inv.settings = Inv.defaults()
        Float.saveSoon(save)
        UI.guard("inventory switch", Inv.relayout)
    end, sections = {
    { title = "Look", rows = {
        { kind = "choice", label = "Layout", tip = "RVF: you at the left, your things beside what is nearby. Interface: its own three columns.",
            choices = LAYOUTS, get = function() return Inv.settings.layout end, set = function(v) Inv.set("layout", v) end },
        { kind = "choice", label = "Items as", tip = "The compact list shows about twice as many items, one a line.",
            choices = VIEWS, get = function() return Inv.settings.view end, set = function(v) Inv.set("view", v) end },
        { kind = "tick", label = "Proximity list", tip = "Proximity Inventory's list of everything nearby, on top of each container's own list.",
            get = function() return Inv.settings.proximity == true end, set = function(v) Inv.set("proximity", v) end },
    } },
} }
UI.Settings.addPage(Inv.PAGE)

-- One tick after the start, so the wraps go around those of Interface: Plus
local started = false
Events.OnGameStart.Add(function() started = true end)
Events.OnTick.Add(function()
    if started then
        started = false
        UI.guard("inventory", Inv.install)
    end
    putBack()
end)

return Inv
