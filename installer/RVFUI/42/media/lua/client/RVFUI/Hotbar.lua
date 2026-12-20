require "ISUI/ISUIElement"
require "Hotbar/ISHotbar"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local function sz(v) return math.floor(v * Theme.scale() + 0.5) end
if UI.Hotbar then return end

local Bar = {}
UI.Hotbar = Bar

local SLOT = 60
local GAP = 6
local PAD = 8
local AMMO_W = 132
local BOTTOM = 16

function Bar.weaponInfo(item)
    if not item or not instanceof(item, "HandWeapon") then return nil end
    local okA, aimed = pcall(item.isAimedFirearm, item)
    if not okA or not aimed then return nil end
    local max = item:getMaxAmmo() or 0
    local loaded = item:getCurrentAmmoCount() or 0
    local okC, chambered = pcall(item.isRoundChambered, item)
    local okJ, jammed = pcall(item.isJammed, item)
    local okF, mode = pcall(item.getFireMode, item)
    local rounds = tostring(loaded)
    if okC and chambered then rounds = rounds .. "+1" end
    return {
        rounds = max > 0 and (rounds .. " / " .. max) or rounds,
        mode = okF and mode or nil,
        jammed = okJ and jammed == true,
    }
end

local function number(item, name)
    local fn = item[name]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, item)
    return ok and type(v) == "number" and v or nil
end

function Bar.condition(item)
    local max = number(item, "getConditionMax")
    if not max or max <= 0 then return nil end
    return (number(item, "getCondition") or max) / max
end

function Bar.fill(item)
    local ok, fc = pcall(item.getFluidContainer, item)
    if not ok or not fc then return nil end
    local cap = fc:getCapacity()
    if not cap or cap <= 0 then return nil end
    return fc:getAmount() / cap
end

local function keyText(hotbar, i)
    local ok, key = pcall(hotbar.getKeyForIndex, hotbar, i)
    if ok and key and key > 0 and getKeyName then
        local okN, name = pcall(getKeyName, key)
        if okN and name then return name end
    end
    return tostring(i)
end

function Bar.slots(hotbar, player)
    local list = {}
    if not hotbar or not hotbar.availableSlot then return list end
    local indexes = {}
    for i in pairs(hotbar.availableSlot) do table.insert(indexes, i) end
    table.sort(indexes)
    for _, i in ipairs(indexes) do
        local item = hotbar.attachedItems and hotbar.attachedItems[i]
        local slot = hotbar.availableSlot[i]
        local slotName = slot and slot.slotType and getTextOrNull and getTextOrNull("IGUI_HotbarAttachment_" .. tostring(slot.slotType))
        table.insert(list, {
            number = i,
            item = item,
            name = item and item:getDisplayName() or "",
            slotName = slotName or (slot and slot.name) or "",
            key = keyText(hotbar, i),
            condition = item and Bar.condition(item),
            fill = item and Bar.fill(item),
            inHand = item ~= nil and (player:isPrimaryHandItem(item) or player:isSecondaryHandItem(item)),
        })
    end
    return list
end

local Panel = ISUIElement:derive("RVFUIHotbar")
Bar.Panel = Panel

local DRAG_START = 6
local WARN_AT = 0.25

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, 10, sz(SLOT) + PAD * 2)
    o.pn = pn
    o.list = {}
    o.fontH = Theme.fontHeight()
    o.shownUntil = 0
    o.signature = ""
    return o
end

function Panel:hotbar()
    return getPlayerHotbar(self.pn)
end

function Panel:signatureOf()
    local parts = {}
    for _, s in ipairs(self.list) do parts[#parts + 1] = tostring(s.item) .. tostring(s.inHand) end
    return table.concat(parts, ";")
end

function Panel:hidden(now)
    if not UI.options.hotbarAutoHide then return false end
    local sig = self:signatureOf()
    local mouseNear = getMouseY and getMouseY() > getCore():getScreenHeight() - self.height - BOTTOM - 60
    if sig ~= self.signature or mouseNear or ISMouseDrag.dragging or self.drag or self.weapon then
        self.signature = sig
        self.shownUntil = now + 4000
    end
    return now > self.shownUntil
end

function Panel:prerender()
    self.fontH = Theme.fontHeight()
    local player = getSpecificPlayer(self.pn)
    if not player or player:isDead() then
        self.list, self.weapon = {}, nil
        return
    end
    self.list = Bar.slots(self:hotbar(), player)
    self.weapon = Bar.weaponInfo(player:getPrimaryHandItem())
    local w = PAD * 2 + #self.list * (sz(SLOT) + GAP) - GAP
    if self.weapon then w = w + GAP + sz(AMMO_W) end
    if #self.list == 0 and not self.weapon then w = 0 end
    if self:hidden(getTimestampMs()) then w = 0 end
    self:setWidth(w)
    self:setX(math.floor((getCore():getScreenWidth() - w) / 2))
    self:setY(getCore():getScreenHeight() - self.height - BOTTOM)
end

function Panel:slotAt(x, y)
    if y < PAD or y > PAD + sz(SLOT) then return nil end
    local i = math.floor((x - PAD) / (sz(SLOT) + GAP)) + 1
    local s = self.list[i]
    if not s or x > PAD + (i - 1) * (sz(SLOT) + GAP) + sz(SLOT) then return nil end
    return s
end

function Panel:draggedItems()
    if self.drag and self.drag.active then return { self.drag.item } end
    if ISMouseDrag.dragging and ISInventoryPane and ISInventoryPane.getActualItems then
        local ok, items = pcall(ISInventoryPane.getActualItems, ISMouseDrag.dragging)
        if ok then return items end
    end
    return nil
end

function Panel:fitting(s, items)
    local hotbar = self:hotbar()
    local slot = hotbar and hotbar.availableSlot[s.number]
    if not slot then return nil end
    for _, item in ipairs(items) do
        if item ~= s.item and item:getAttachmentType() and hotbar:canBeAttached(slot, item) then return item end
    end
    return nil
end

function Panel:meter(x, y, w, f, c)
    self:drawRect(x, y, w, 4, 0.8 * self.alpha, C.faint.r, C.faint.g, C.faint.b)
    self:drawRect(x, y, math.max(1, math.floor(w * math.min(1, f))), 4, self.alpha, c.r, c.g, c.b)
end

function Panel:drawSlot(s, x, dragged, over)
    local a = self.alpha
    local c = s.inHand and C.select or C.row
    self:drawRect(x, PAD, sz(SLOT), sz(SLOT), 0.95 * a, c.r, c.g, c.b)
    local edge
    if dragged and over then
        edge = self:fitting(s, dragged) and C.good or C.warn
    elseif dragged and self:fitting(s, dragged) then
        edge = C.good
    elseif s.inHand then
        edge = C.accent
    elseif s.condition and s.condition <= WARN_AT and UI.options.hotbarWarn then
        edge = C.warn
    end
    if edge then self:drawRectBorder(x, PAD, sz(SLOT), sz(SLOT), a, edge.r, edge.g, edge.b) end
    if self.drag and self.drag.active and self.drag.from == s.number then a = a * 0.35 end
    if s.item then
        local tex = s.item:getTex()
        if tex then self:drawTextureScaledAspect(tex, x + 14, PAD + 10, sz(SLOT) - 28, sz(SLOT) - 28, a, 1, 1, 1) end
        Theme.text(self, Theme.fit(s.name, sz(SLOT) - 8), x + 4, PAD + sz(SLOT) - self.fontH - 8, C.text, a)
    else
        Theme.text(self, Theme.fit(s.slotName, sz(SLOT) - 8), x + 4, PAD + sz(SLOT) / 2 - self.fontH / 2, C.faint, a)
    end
    Theme.text(self, s.key, x + 5, PAD + 2, s.inHand and C.accent or C.dim, a)
    if s.condition and s.condition < 1 then
        self:meter(x + 4, PAD + sz(SLOT) - 6, sz(SLOT) - 8, s.condition, s.condition <= WARN_AT and C.warn or C.good)
    end
    if s.fill then
        self:drawRect(x + sz(SLOT) - 6, PAD + 4, 3, sz(SLOT) - 14, 0.8 * a, C.faint.r, C.faint.g, C.faint.b)
        local h = math.floor((sz(SLOT) - 14) * math.min(1, s.fill))
        self:drawRect(x + sz(SLOT) - 6, PAD + 4 + sz(SLOT) - 14 - h, 3, h, a, C.water.r, C.water.g, C.water.b)
    end
end

function Panel:render()
    if self.width <= 0 then return end
    self.alpha = (UI.options.hotbarOpacity or 92) / 100
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.92 * self.alpha)
    local dragged = self:draggedItems()
    local over = self:isMouseOver() and self:slotAt(self:getMouseX(), self:getMouseY())
    local x = PAD
    for _, s in ipairs(self.list) do
        self:drawSlot(s, x, dragged, over == s)
        x = x + sz(SLOT) + GAP
    end
    local wpn = self.weapon
    if wpn then
        self:drawRect(x, PAD, sz(AMMO_W), sz(SLOT), 0.95 * self.alpha, C.row.r, C.row.g, C.row.b)
        Theme.text(self, wpn.rounds, x + 10, PAD + 8, wpn.jammed and C.warn or C.text, self.alpha, Theme.titleFont())
        local line = wpn.jammed and "JAMMED" or (wpn.mode or "")
        Theme.text(self, line, x + 10, PAD + sz(SLOT) - self.fontH - 6, wpn.jammed and C.warn or C.dim, self.alpha)
    end
    if self.drag and self.drag.active then
        local tex = self.drag.item:getTex()
        if tex then self:drawTextureScaledAspect(tex, self:getMouseX() - 16, self:getMouseY() - 16, 32, 32, 0.9, 1, 1, 1) end
    end
end

function Panel:onMouseDown(x, y)
    local s = self:slotAt(x, y)
    if not s then return false end
    self.press = { slot = s, x = x, y = y }
    return true
end

function Panel:onMouseMove(dx, dy)
    local p = self.press
    if p and p.slot.item and not self.drag then
        local mx, my = self:getMouseX(), self:getMouseY()
        if math.abs(mx - p.x) + math.abs(my - p.y) >= DRAG_START then
            self.drag = { from = p.slot.number, item = p.slot.item, active = true }
        end
    end
end

function Panel:onMouseMoveOutside(dx, dy)
    self:onMouseMove(dx, dy)
end

function Panel:reorder(from, to)
    local hotbar = self:hotbar()
    local item = from.item
    local target = hotbar.availableSlot[to.number]
    if not item or not target or not hotbar:canBeAttached(target, item) then return false end
    local occupant = to.item
    hotbar:removeItem(item, true)
    hotbar:attachItem(item, target.def.attachments[item:getAttachmentType()], to.number, target.def, true)
    local home = hotbar.availableSlot[from.number]
    if occupant and home and occupant:getAttachmentType() and hotbar:canBeAttached(home, occupant) then
        ISTimedActionQueue.add(ISAttachItemHotbar:new(hotbar.chr, occupant,
            home.def.attachments[occupant:getAttachmentType()], from.number, home.def))
    end
    return true
end

function Panel:onMouseUp(x, y)
    local press, drag = self.press, self.drag
    self.press, self.drag = nil, nil
    local s = self:slotAt(x, y)
    if ISMouseDrag.dragging then
        local items = self:draggedItems()
        local item = s and items and self:fitting(s, items)
        if item then
            local hotbar = self:hotbar()
            local slot = hotbar.availableSlot[s.number]
            hotbar:attachItem(item, slot.def.attachments[item:getAttachmentType()], s.number, slot.def, true)
            return true
        end
        return false
    end
    if drag then
        if s and s.number ~= drag.from then
            local from
            for _, e in ipairs(self.list) do if e.number == drag.from then from = e end end
            if from then self:reorder(from, s) end
        end
        return true
    end
    if press and s and s == press.slot then
        local hotbar = self:hotbar()
        if hotbar:isAllowedToActivateSlot() then hotbar:activateSlot(s.number) end
        return true
    end
    return s ~= nil
end

function Panel:onMouseUpOutside(x, y)
    self.press, self.drag = nil, nil
end

function Panel:onRightMouseDown(x, y)
    return self:slotAt(x, y) ~= nil
end

function Panel:onRightMouseUp(x, y)
    local s = self:slotAt(x, y)
    if not s then return false end
    self:hotbar():doMenu(s.number)
    return true
end

local function wrapGameHotbar()
    if ISHotbar.rvfWrapped then return end
    local render, prerender = ISHotbar.render, ISHotbar.prerender
    ISHotbar.render = function(self)
        if Bar.panel and self.playerNum == 0 then return end
        return render(self)
    end
    ISHotbar.prerender = function(self)
        if Bar.panel and self.playerNum == 0 then return end
        if prerender then return prerender(self) end
    end
    ISHotbar.rvfWrapped = true
end

local function wrapInterfaceHotbar()
    local cls = ViewpointUI and ViewpointUI.HUD and ViewpointUI.HUD.Hotbar
    if type(cls) ~= "table" or cls.rvfWrapped then return end
    for _, name in ipairs({ "prerender", "render" }) do
        local own = cls[name]
        cls[name] = function(self, ...)
            if Bar.panel then return end
            if own then return own(self, ...) end
        end
    end
    cls.rvfWrapped = true
end

function Bar.ensure()
    if not getSpecificPlayer(0) then return end
    wrapGameHotbar()
    wrapInterfaceHotbar()
    if UI.options.hudHotbar and not Bar.panel then
        Bar.panel = Panel:new(0)
        Bar.panel:initialise()
        Bar.panel:instantiate()
        Bar.panel:addToUIManager()
    elseif not UI.options.hudHotbar and Bar.panel then
        Bar.panel:removeFromUIManager()
        Bar.panel = nil
    end
end

table.insert(UI.onOptionsApplied, Bar.ensure)

return Bar
