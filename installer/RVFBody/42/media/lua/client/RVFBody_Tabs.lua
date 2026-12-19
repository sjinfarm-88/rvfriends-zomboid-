require "ISUI/ISPanel"
require "ISUI/ISCollapsableWindow"
require "RVFBody_Client"
require "RVFBody_Figure"

local B = RVFBody
local UI = {}
B.UI = UI

local COL = {
    natural = { 0.85, 0.88, 0.87 }, cyber = { 0.18, 0.78, 0.75 }, bio = { 0.47, 0.70, 0.35 },
    elf = { 0.85, 0.70, 0.29 }, off = { 0.45, 0.48, 0.47 }, bad = { 1.0, 0.44, 0.35 }, dim = { 0.62, 0.68, 0.66 },
}
local FS, FM = UIFont.Small, UIFont.Medium

local function fh(font) return getTextManager():getFontHeight(font) end
local function pct(v) return tostring(math.floor((v or 0) + 0.5)) .. "%" end
local function name(fullType) return getItemNameFromFullType(fullType) end

RVFBodyPanel = ISPanel:derive("RVFBodyPanel")

function RVFBodyPanel:new(x, y, w, h, player, view)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.view = view
    o.scroll = 0
    o.contentH = h
    o.hits = {}
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0.35 }
    o.borderColor = { r = 0.3, g = 0.35, b = 0.34, a = 0.6 }
    return o
end

function RVFBodyPanel:text(t, x, y, c, font)
    c = c or COL.natural
    self:drawText(t, x, y - self.scroll, c[1], c[2], c[3], 1, font or FS)
end

function RVFBodyPanel:box(x, y, w, h, c, a)
    self:drawRect(x, y - self.scroll, w, h, a or 1, c[1], c[2], c[3])
end

function RVFBodyPanel:bar(x, y, w, v, c)
    self:box(x, y, w, 6, { 0.2, 0.24, 0.23 })
    self:box(x, y, math.max(0, math.min(1, v)) * w, 6, c)
end

local function buttonW(label) return getTextManager():MeasureStringX(FS, label) + 16 end

function RVFBodyPanel:button(label, x, y, fn, arg)
    local w = buttonW(label)
    local h = fh(FS) + 6
    self:box(x, y, w, h, { 0.18, 0.23, 0.22 })
    self:drawRectBorder(x, y - self.scroll, w, h, 1, 0.35, 0.42, 0.40)
    self:text(label, x + 8, y + 3)
    table.insert(self.hits, { x = x, y = y, w = w, h = h, fn = fn, arg = arg })
    return w
end

function RVFBodyPanel:onMouseUp(x, y)
    for _, hit in ipairs(self.hits) do
        local hy = hit.y - self.scroll
        if x >= hit.x and x <= hit.x + hit.w and y >= hy and y <= hy + hit.h then
            hit.fn(self, hit.arg)
            return true
        end
    end
    return false
end

function RVFBodyPanel:onMouseWheel(del)
    local maxScroll = math.max(0, self.contentH - self.height)
    self.scroll = math.max(0, math.min(maxScroll, self.scroll + del * 40))
    return true
end

function RVFBodyPanel:prerender()
    ISPanel.prerender(self)
end

function RVFBodyPanel:render()
    self.hits = {}
    self:setStencilRect(0, 0, self.width, self.height)
    local rec = B.Client.get(self.player) or B.newRecord()
    local y = self.view == "body" and self:drawBody(rec) or self:drawImplants(rec)
    self.contentH = y + 10
    self:clearStencilRect()
end

local function slotState(rec, slotId)
    local e = rec.slots[slotId]
    if not e then
        local h = B.heritages[rec.heritage]
        if h and h.elven and (slotId == "ears" or slotId == "eyes") then
            return getText("UI_rvfbody_stateElven"), COL.elf
        end
        local dmg = rec.organs and rec.organs[slotId]
        if dmg then return getText("UI_rvfbody_stateBruised", pct(dmg)), COL.bad end
        return getText("UI_rvfbody_stateNatural"), COL.natural
    end
    local def = B.implants[e.item]
    if not def then return name(e.item), COL.off end
    if def.kind == "bio" then
        if (e.settle or 0) < 100 then
            return getText("UI_rvfbody_stateSettling", name(e.item), pct(e.settle)), COL.bio
        end
        return name(e.item), COL.bio
    end
    if e.off then return getText("UI_rvfbody_stateSwitchedOff", name(e.item)), COL.off end
    if not B.isWorking(e) then return getText("UI_rvfbody_stateOff", name(e.item)), COL.off end
    return getText("UI_rvfbody_statePower", name(e.item), pct(e.power)), COL.cyber
end

function RVFBodyPanel:drawBody(rec)
    local pad = 12
    local figW = math.max(180, math.floor((self.width - pad * 2) * 0.48))
    local figH = math.floor(figW * 1.9)
    local fx, fy = pad, pad + fh(FM) + 8
    self:text(getText("UI_rvfbody_tabBody"), pad, pad, COL.natural, FM)
    if not self.figure then
        self.figure = RVFBodyFigure:new(fx, fy, figW, figH, self.player)
        self.figure:initialise()
        self:addChild(self.figure)
    end
    local f = self.figure
    f:setX(fx); f:setY(fy - self.scroll); f:setWidth(figW); f:setHeight(figH)
    f:setVisible(fy - self.scroll + figH > 0 and fy - self.scroll < self.height)
    local x = fx + figW + 16
    local y = fy
    local lh = fh(FS) + 6
    for _, slotId in ipairs(B.slotOrder) do
        local s, c = slotState(rec, slotId)
        self:box(x, y + 4, 8, 8, c)
        self:text(getText("UI_rvfbody_slot_" .. slotId), x + 14, y, COL.dim)
        y = y + lh - 4
        self:text(s, x + 14, y, c)
        y = y + lh
    end
    y = math.max(y, fy + figH) + 4
    self:text(getText("UI_rvfbody_figureHelp"), pad, y, COL.dim)
    y = y + lh + 6
    local limbs = B.tocLimbs(self.player)
    y = self:drawCapacities(rec, limbs, pad, y, self.width - pad * 2)
    y = self:drawBlood(rec, pad, y, self.width - pad * 2)
    self:text(getText("UI_rvfbody_limbs"), pad, y, COL.natural, FM)
    y = y + fh(FM) + 4
    if not limbs then
        self:text(getText("UI_rvfbody_noToc"), pad, y, COL.dim)
        return y + lh
    end
    for _, limb in ipairs(B.TOC_LIMBS) do
        local l = limbs[limb]
        local s, c = getText("UI_rvfbody_stateNatural"), COL.natural
        if l.cut and l.prosthesis then
            s, c = getText("UI_rvfbody_stateProsthesis", l.prostType and name(l.prostType) or "?"), COL.cyber
        elseif l.cut then
            s, c = getText("UI_rvfbody_stateMissing"), COL.bad
        end
        self:box(pad, y + 4, 8, 8, c)
        self:text(getText("UI_rvfbody_limb_" .. limb), pad + 14, y, COL.dim)
        self:text(s, pad + 140, y, c)
        y = y + lh
    end
    return y
end

local function capColour(v)
    if v >= 100 then return COL.cyber end
    if v >= 70 then return COL.elf end
    return COL.bad
end

function RVFBodyPanel:drawBlood(rec, x, y, w)
    self:text(getText("UI_rvfbody_bloodHead"), x, y, COL.natural, FM)
    y = y + fh(FM) + 4
    local lh = fh(FS) + 4
    local b = rec.blood or { ml = B.BLOOD_FULL, type = "?" }
    local v = B.bloodPct(rec) * 100
    self:text(getText("UI_rvfbody_bloodLine", b.type, tostring(math.floor(b.ml))), x, y, COL.dim)
    self:bar(x + 200, y + 5, w - 260, v / 100, capColour(v))
    self:text(pct(v), x + w - 52, y, capColour(v))
    y = y + lh
    for _, organ in ipairs(B.slotOrder) do
        local dmg = rec.organs and rec.organs[organ]
        if dmg and B.ORGANS[organ] and not rec.slots[organ] then
            self:text(getText("UI_rvfbody_organLine", getText("UI_rvfbody_slot_" .. organ), pct(dmg)), x, y, COL.bad)
            y = y + lh
        end
    end
    if rec.concussion then
        local left = math.max(0, rec.concussion - getGameTime():getWorldAgeHours())
        self:text(getText("UI_rvfbody_concussionLine", tostring(math.ceil(left))), x, y, COL.bad)
        y = y + lh
    end
    return y + 10
end

function RVFBodyPanel:drawCapacities(rec, limbs, x, y, w)
    self:text(getText("UI_rvfbody_capacitiesHead"), x, y, COL.natural, FM)
    y = y + fh(FM) + 4
    local caps = B.capacities(self.player, rec, limbs)
    local lh = fh(FS) + 4
    local barX = x + 130
    local barW = w - 190
    for _, cap in ipairs(B.CAPACITIES) do
        local v = caps[cap]
        self:text(getText("UI_rvfbody_cap_" .. cap), x, y, COL.dim)
        self:bar(barX, y + 5, barW, v / 150, capColour(v))
        self:box(barX + barW * 100 / 150, y + 3, 1, 10, COL.natural)
        self:text(pct(v), barX + barW + 8, y, capColour(v))
        y = y + lh
    end
    return y + 10
end

function RVFBodyPanel:drawLoad(rec, x, y, w)
    local used, cap = B.load(rec, B.tocLimbs(self.player)), B.capacity(self.player)
    local over = used > cap
    self:text(getText("UI_rvfbody_capacityHead"), x, y, COL.natural, FM)
    y = y + fh(FM) + 4
    self:text(getText("UI_rvfbody_capacityUsed", tostring(used), tostring(cap)), x + 10, y, over and COL.bad)
    y = y + fh(FS) + 4
    self:bar(x + 10, y, w - 20, cap > 0 and used / cap or 1, over and COL.bad or COL.cyber)
    y = y + 12
    if over then
        self:text(getText("UI_rvfbody_capacityOver"), x + 10, y, COL.bad)
        y = y + fh(FS) + 4
    end
    if (rec.antiRej or 0) > getGameTime():getWorldAgeHours() then
        self:text(getText("UI_rvfbody_antiRejectionOn"), x + 10, y, COL.bio)
        y = y + fh(FS) + 4
    end
    return y + 10
end

local function onToggle(panel, slotId)
    B.Client.toggle(panel.player, slotId)
end

local function onRepair(panel, slotId)
    B.Client.repair(panel.player, slotId)
end

local function onRemove(panel, slotId)
    B.Client.queueSurgery(panel.player, panel.player, nil, slotId, "remove")
end

local function onCharge(panel)
    B.Client.charge(panel.player)
end

local function traitLabel(id)
    local ok, label = pcall(function() return CharacterTraitDefinition.getCharacterTraitDefinition(B.trait(id)):getLabel() end)
    return ok and label or id
end

local function onReverie(panel)
    B.Client.reverie(panel.player)
end

local function onBranch(panel, branchId)
    B.Client.chooseBranch(panel.player, branchId)
end

function RVFBodyPanel:drawBranches(rec, h, x, y, w)
    local lh = fh(FS) + 4
    local chosen = B.branchOf(rec)
    if chosen then
        self:text(getText("UI_rvfbody_pathChosen", getText("UI_rvfbody_branch_" .. chosen.id)), x, y, COL.elf)
        self:text(getText("UI_rvfbody_branchDesc_" .. chosen.id), x, y + lh, COL.dim)
        return y + lh * 2
    end
    local canPick = (rec.genes.level or 1) >= 5
    self:text(getText(canPick and "UI_rvfbody_pathPick" or "UI_rvfbody_pathAt5"), x, y, canPick and COL.elf or COL.dim)
    y = y + lh
    for _, b in ipairs(h.branches) do
        local label = getText("UI_rvfbody_branch_" .. b.id)
        if canPick then
            self:button(label, x, y, onBranch, b.id)
            self:text(getText("UI_rvfbody_branchDesc_" .. b.id), x + buttonW(label) + 8, y + 3, COL.dim)
            y = y + lh + 8
        else
            self:text(label .. ": " .. getText("UI_rvfbody_branchDesc_" .. b.id), x + 10, y, COL.dim)
            y = y + lh
        end
    end
    return y
end

function RVFBodyPanel:drawHeritage(rec, x, y, w)
    local h = B.heritages[rec.heritage]
    local lh = fh(FS) + 4
    if not h then
        self:text(getText("UI_rvfbody_human"), x, y, COL.natural, FM)
        self:text(getText("UI_rvfbody_humanDesc"), x, y + fh(FM) + 2, COL.dim)
        return y + fh(FM) + lh + 8
    end
    local g = rec.genes or { level = 1, xp = 0 }
    local top = y
    self:box(x, y, w, 10, { 0.16, 0.14, 0.06 }, 0.9)
    y = y + 8
    self:text(getText("UI_rvfbody_elfLevel", getText("UI_rvfbody_lineage_" .. h.id), tostring(g.level), tostring(h.maxLevel)), x + 10, y, COL.elf, FM)
    y = y + fh(FM) + 4
    if g.level < h.maxLevel then
        self:bar(x + 10, y, w - 20, g.xp / B.levelNeed(g.level), COL.elf)
        y = y + 10
        self:text(getText("UI_rvfbody_elfXp", tostring(math.floor(g.xp)), tostring(B.levelNeed(g.level))), x + 10, y, COL.dim)
        y = y + lh
    end
    local fx = h.atLevel(g.level, rec.branch)
    self:text(getText("UI_rvfbody_elfNow", pct((1 - fx.hungerMul) * 100), pct((1 - fx.panicMul) * 100)), x + 10, y, COL.natural)
    y = y + lh
    self:text(getText("UI_rvfbody_born_" .. h.id), x + 10, y, COL.dim)
    y = y + lh
    if h.drawback then
        self:text(getText("UI_rvfbody_price", getText("UI_rvfbody_drawback_" .. h.drawback)), x + 10, y, COL.bad)
        y = y + lh
    end
    self:text(getText(h.noImplants and "UI_rvfbody_noImplants" or "UI_rvfbody_implantsOk"), x + 10, y, COL.dim)
    y = y + lh
    for _, u in ipairs(h.unlocks) do
        if u[1] <= h.maxLevel then
            local done = g.level >= u[1]
            self:text(getText(done and "UI_rvfbody_unlockDone" or "UI_rvfbody_unlockAt", tostring(u[1]), traitLabel(u[2])), x + 10, y, done and COL.elf or COL.dim)
            y = y + lh
        end
    end
    if h.branches then
        y = self:drawBranches(rec, h, x + 10, y + 4, w - 20)
    end
    if h.reverie then
        y = y + 4
        if rec.reverie then
            self:text(getText("UI_rvfbody_inReverie"), x + 10, y, COL.elf)
            y = y + lh
        else
            self:button(getText("UI_rvfbody_reverie"), x + 10, y, onReverie)
            y = y + lh + 8
        end
    end
    self:drawRectBorder(x, top - self.scroll, w, y - top + 6, 0.8, 0.55, 0.45, 0.18)
    return y + 14
end

function RVFBodyPanel:drawImplants(rec)
    local pad = 12
    local w = self.width - pad * 2
    local lh = fh(FS) + 4
    local y = pad
    self:text(getText("UI_rvfbody_tabImplants"), pad, y, COL.natural, FM)
    y = y + fh(FM) + 8
    y = self:drawHeritage(rec, pad, y, w)
    local h0 = B.heritages[rec.heritage]
    if not (h0 and h0.noImplants) then y = self:drawLoad(rec, pad, y, w) end
    self:text(getText("UI_rvfbody_installedHead"), pad, y, COL.natural, FM)
    y = y + fh(FM) + 4
    local any, anyCyber = false, false
    for _, slotId in ipairs(B.slotOrder) do
        local e = rec.slots[slotId]
        local def = e and B.implants[e.item]
        if def then
            any = true
            local top = y
            local c = def.kind == "bio" and COL.bio or COL.cyber
            self:text(name(e.item), pad + 10, y + 6, c, FM)
            local label = getText("UI_rvfbody_remove")
            self:button(label, pad + w - buttonW(label) - 8, y + 6, onRemove, slotId)
            y = y + fh(FM) + 10
            self:text(getText("UI_rvfbody_slot_" .. slotId) .. " - " .. getText(def.kind == "bio" and "UI_rvfbody_kindBio" or "UI_rvfbody_kindCyber"), pad + 10, y, COL.dim)
            y = y + lh
            self:text(getText("UI_rvfbody_fx_" .. e.item:gsub("^RVFBody%.", "")), pad + 10, y, COL.natural)
            y = y + lh
            local tier = B.tierOf(def, e.tier)
            self:text(getText("UI_rvfbody_tierLine", getText("UI_rvfbody_tier_" .. tier), pct(B.TIERS[tier].eff * 100)), pad + 10, y, COL.dim)
            y = y + lh
            if def.kind == "cyber" then
                local bx = pad + 10
                bx = bx + self:button(getText(e.off and "UI_rvfbody_turnOn" or "UI_rvfbody_turnOff"), bx, y, onToggle, slotId) + 6
                local kit = self.player:getInventory():getFirstTypeRecurse(B.REPAIR_KIT_TYPE)
                if kit and kit:getCurrentUsesFloat() > 0 and ((e.cond or 0) < 100 or e.fault) then
                    self:button(getText("UI_rvfbody_repair"), bx, y, onRepair, slotId)
                end
                y = y + lh + 8
                if e.fault then
                    self:text(getText("UI_rvfbody_fault_" .. e.fault), pad + 10, y, COL.bad)
                    y = y + lh
                end
                if B.needsPower(def) then
                    anyCyber = true
                    self:text(getText("UI_rvfbody_power", pct(e.power)), pad + 10, y, COL.dim)
                    self:bar(pad + 120, y + 5, w - 140, (e.power or 0) / 100, COL.cyber)
                    y = y + lh
                elseif def.source then
                    self:text(getText("UI_rvfbody_source_" .. def.source), pad + 10, y, COL.dim)
                    y = y + lh
                end
                self:text(getText("UI_rvfbody_condition", pct(e.cond)), pad + 10, y, COL.dim)
                self:bar(pad + 120, y + 5, w - 140, (e.cond or 0) / 100, COL.bio)
                y = y + lh
            else
                self:text(getText("UI_rvfbody_settle", pct(e.settle)), pad + 10, y, COL.dim)
                self:bar(pad + 120, y + 5, w - 140, (e.settle or 0) / 100, COL.bio)
                y = y + lh
            end
            self:drawRectBorder(pad, top - self.scroll, w, y - top + 4, 0.8, c[1] * 0.6, c[2] * 0.6, c[3] * 0.6)
            y = y + 10
        end
    end
    if not any then
        local h = B.heritages[rec.heritage]
        self:text(getText(h and h.noImplants and "UI_rvfbody_noImplants" or "UI_rvfbody_noneInstalled"), pad, y, COL.dim)
        y = y + lh
    end
    if anyCyber then
        self:button(getText("UI_rvfbody_charge"), pad, y, onCharge)
        y = y + lh + 10
    end
    y = y + 6
    self:text(getText("UI_rvfbody_catalogue"), pad, y, COL.natural, FM)
    y = y + fh(FM) + 4
    local types = {}
    for t in pairs(B.implants) do table.insert(types, t) end
    table.sort(types, function(a, b) return (B.slots[B.implants[a].slot].order or 0) < (B.slots[B.implants[b].slot].order or 0) end)
    local inv = self.player:getInventory()
    for _, t in ipairs(types) do
        local def = B.implants[t]
        local c = def.kind == "bio" and COL.bio or COL.cyber
        local have = inv:containsTypeRecurse((t:gsub("^RVFBody%.", ""))) and ("  " .. getText("UI_rvfbody_carried")) or ""
        self:box(pad, y + 4, 8, 8, c)
        self:text(name(t) .. have, pad + 14, y, c)
        y = y + lh
        self:text(getText("UI_rvfbody_slot_" .. def.slot) .. ": " .. getText("UI_rvfbody_fx_" .. t:gsub("^RVFBody%.", "")), pad + 14, y, COL.dim)
        y = y + lh + 2
    end
    return y
end

RVFBodyWindow = ISCollapsableWindow:derive("RVFBodyWindow")

function RVFBodyWindow:new(player)
    local w, h = 560, 620
    local o = ISCollapsableWindow.new(self, getCore():getScreenWidth() / 2 - w / 2, getCore():getScreenHeight() / 2 - h / 2, w, h)
    o.player = player
    o.title = getText("UI_rvfbody_window")
    o.resizable = false
    return o
end

function RVFBodyWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    local top = self:titleBarHeight() + 6
    local bh = fh(FS) + 8
    self.tabs = {}
    local x = 8
    for _, v in ipairs({ "body", "implants" }) do
        local label = getText(v == "body" and "UI_rvfbody_tabBody" or "UI_rvfbody_tabImplants")
        local bw = getTextManager():MeasureStringX(FS, label) + 20
        local b = ISButton:new(x, top, bw, bh, label, self, RVFBodyWindow.onTab)
        b.internal = v
        b:initialise()
        self:addChild(b)
        self.tabs[v] = b
        x = x + bw + 6
    end
    local py = top + bh + 6
    self.panel = RVFBodyPanel:new(8, py, self.width - 16, self.height - py - 8, self.player, "body")
    self.panel:initialise()
    self:addChild(self.panel)
    self:onTab(self.tabs.body)
end

function RVFBodyWindow:onTab(button)
    self.panel.view = button.internal
    self.panel.scroll = 0
    for v, b in pairs(self.tabs) do
        b.backgroundColor = v == button.internal and { r = 0.18, g = 0.35, b = 0.33, a = 1 } or { r = 0, g = 0, b = 0, a = 0.6 }
    end
end

function RVFBodyWindow:close()
    ISCollapsableWindow.close(self)
    self:removeFromUIManager()
    UI.window = nil
end

function UI.open(player)
    if UI.window then
        UI.window:close()
        return
    end
    UI.window = RVFBodyWindow:new(player)
    UI.window:initialise()
    UI.window:addToUIManager()
end

local function makeTab(view)
    return function(player, x, y, w, h)
        local p = RVFBodyPanel:new(x, y, w, h, player, view)
        p:initialise()
        p:instantiate()
        return p
    end
end

local function registerTabs()
    if type(RVFUI) ~= "table" or type(RVFUI.registerTab) ~= "function" then return end
    RVFUI.registerTab({ id = "body", title = getText("UI_rvfbody_tabBody"), order = 20, create = makeTab("body"),
        layout = function(panel, w, h) panel:setWidth(w) panel:setHeight(h) end })
    RVFUI.registerTab({ id = "implants", title = getText("UI_rvfbody_tabImplants"), order = 25, create = makeTab("implants"),
        layout = function(panel, w, h) panel:setWidth(w) panel:setHeight(h) end })
end

registerTabs()
