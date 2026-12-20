require "ISUI/ISUIElement"
require "Hotbar/ISHotbar"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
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

function Bar.slots(hotbar, player)
    local list = {}
    if not hotbar or not hotbar.availableSlot then return list end
    local indexes = {}
    for i in pairs(hotbar.availableSlot) do table.insert(indexes, i) end
    table.sort(indexes)
    for _, i in ipairs(indexes) do
        local item = hotbar.attachedItems and hotbar.attachedItems[i]
        table.insert(list, {
            number = i,
            item = item,
            name = item and item:getDisplayName() or "",
            inHand = item ~= nil and (player:isPrimaryHandItem(item) or player:isSecondaryHandItem(item)),
        })
    end
    return list
end

local Panel = ISUIElement:derive("RVFUIHotbar")
Bar.Panel = Panel

function Panel:new(pn)
    local o = ISUIElement.new(self, 0, 0, 10, SLOT + PAD * 2)
    o.pn = pn
    o.list = {}
    o.fontH = Theme.fontHeight(UIFont.Small)
    return o
end

function Panel:createChildren()
    if self.javaObject then self.javaObject:setConsumeMouseEvents(false) end
end

function Panel:prerender()
    local player = getSpecificPlayer(self.pn)
    if not player or player:isDead() then
        self.list, self.weapon = {}, nil
        return
    end
    self.list = Bar.slots(getPlayerHotbar(self.pn), player)
    self.weapon = Bar.weaponInfo(player:getPrimaryHandItem())
    local w = PAD * 2 + #self.list * (SLOT + GAP) - GAP
    if self.weapon then w = w + GAP + AMMO_W end
    if #self.list == 0 and not self.weapon then w = 0 end
    self:setWidth(w)
    self:setX(math.floor((getCore():getScreenWidth() - w) / 2))
    self:setY(getCore():getScreenHeight() - self.height - BOTTOM)
end

function Panel:render()
    if self.width <= 0 then return end
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.92)
    local x = PAD
    for _, s in ipairs(self.list) do
        local c = s.inHand and C.select or C.row
        self:drawRect(x, PAD, SLOT, SLOT, 0.95, c.r, c.g, c.b)
        if s.inHand then self:drawRectBorder(x, PAD, SLOT, SLOT, 1, C.accent.r, C.accent.g, C.accent.b) end
        if s.item then
            local tex = s.item:getTex()
            if tex then self:drawTextureScaledAspect(tex, x + 14, PAD + 10, SLOT - 28, SLOT - 28, 1, 1, 1, 1) end
        end
        Theme.text(self, tostring(s.number), x + 5, PAD + 2, s.inHand and C.accent or C.dim)
        Theme.text(self, Theme.fit(s.name, SLOT - 8), x + 4, PAD + SLOT - self.fontH - 2, C.text)
        x = x + SLOT + GAP
    end
    local wpn = self.weapon
    if wpn then
        self:drawRect(x, PAD, AMMO_W, SLOT, 0.95, C.row.r, C.row.g, C.row.b)
        Theme.text(self, wpn.rounds, x + 10, PAD + 8, wpn.jammed and C.warn or C.text, 1, UIFont.Medium)
        local line = wpn.jammed and "JAMMED" or (wpn.mode or "")
        Theme.text(self, line, x + 10, PAD + SLOT - self.fontH - 6, wpn.jammed and C.warn or C.dim)
    end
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
