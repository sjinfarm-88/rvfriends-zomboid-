require "ISUI/ISPanel"
require "ISUI/ISCollapsableWindow"
require "RVFBody_Client"
require "RVFBody/Animals"
require "RVFBody_Figure"

local B = RVFBody
local UI = {}
B.UI = UI

local COL = {
    natural = { 0.92, 0.91, 0.88 }, cyber = { 0.22, 0.82, 0.78 }, bio = { 0.50, 0.80, 0.40 },
    elf = { 0.90, 0.74, 0.32 }, off = { 0.50, 0.49, 0.46 }, bad = { 0.95, 0.42, 0.32 }, dim = { 0.66, 0.64, 0.60 },
    head = { 0.95, 0.60, 0.22 }, bg = { 0.085, 0.08, 0.075 }, card = { 0.14, 0.13, 0.12 }, line = { 0.28, 0.26, 0.23 },
}
local FS, FM, scale = UIFont.Small, UIFont.Medium, 1
local FIT_MS = 1000

local function fh(font) return getTextManager():getFontHeight(font) end
local function px(n) return math.floor(n * scale + 0.5) end

local function useTextSize(larger)
    local theme = type(RVFUI) == "table" and RVFUI.Theme
    if not theme or not theme.fontShift then return end
    FS = larger and theme.fontShift(1) or theme.font()
    FM = larger and UIFont.Large or theme.titleFont()
    scale = fh(FS) / fh(UIFont.Small)
end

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
    if self.measuring then return end
    self:drawText(t, x, y - self.scroll, c[1], c[2], c[3], 1, font or FS)
end

function RVFBodyPanel:box(x, y, w, h, c, a)
    if self.measuring then return end
    self:drawRect(x, y - self.scroll, w, h, a or 1, c[1], c[2], c[3])
end

function RVFBodyPanel:border(x, y, w, h, c, a)
    if self.measuring then return end
    self:drawRectBorder(x, y - self.scroll, w, h, a, c[1], c[2], c[3])
end

function RVFBodyPanel:bar(x, y, w, v, c)
    self:box(x, y, w, px(6), { 0.2, 0.24, 0.23 })
    self:box(x, y, math.max(0, math.min(1, v)) * w, px(6), c)
end

function RVFBodyPanel:lineBar(x, y, w, v, c)
    self:bar(x, y + math.floor((fh(FS) - px(6)) / 2), w, v, c)
end

local function buttonW(label) return getTextManager():MeasureStringX(FS, label) + px(16) end

function RVFBodyPanel:button(label, x, y, fn, arg)
    local w = buttonW(label)
    local h = fh(FS) + 6
    self:box(x, y, w, h, { 0.18, 0.23, 0.22 })
    self:border(x, y, w, h, { 0.35, 0.42, 0.40 }, 1)
    self:text(label, x + px(8), y + 3)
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
    self:drawRect(0, 0, self.width, self.height, 0.97, COL.bg[1], COL.bg[2], COL.bg[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, COL.line[1], COL.line[2], COL.line[3])
end

function RVFBodyPanel:card(x, y, w, h, c)
    self:box(x, y, w, h, COL.card, 0.95)
    self:box(x, y, 3, h, c or COL.line)
    self:border(x, y, w, h, COL.line, 0.8)
end

function RVFBodyPanel:heading(t, x, y, w)
    self:text(t, x, y, COL.head, FM)
    y = y + fh(FM) + 2
    self:box(x, y, w, 1, COL.line)
    return y + 6
end

function RVFBodyPanel:belowTitle(pad)
    if self.rvf and self.rvf.host == "page" then return pad end
    return pad + fh(FM) + 10
end

function RVFBodyPanel:title(textId, pad)
    local top = self:belowTitle(pad)
    if top > pad then self:text(getText(textId), pad, self.view == "implants" and pad or pad + self.scroll, COL.head, FM) end
    return top
end

function RVFBodyPanel:icon(fullType, x, y, size)
    if self.measuring then return end
    local script = getScriptManager():FindItem(fullType)
    local tex = script and script:getNormalTexture()
    if tex then self:drawTextureScaled(tex, x, y - self.scroll, size, size, 1, 1, 1, 1) end
end

local function wrap(t, width)
    local lines, cur = {}, ""
    for word in tostring(t):gmatch("%S+") do
        local try = cur == "" and word or (cur .. " " .. word)
        if cur ~= "" and getTextManager():MeasureStringX(FS, try) > width then
            table.insert(lines, cur)
            cur = word
        else
            cur = try
        end
    end
    if cur ~= "" then table.insert(lines, cur) end
    return lines
end

function RVFBodyPanel:para(t, x, y, w, c)
    for _, line in ipairs(wrap(t, w)) do
        self:text(line, x, y, c)
        y = y + fh(FS) + 4
    end
    return y
end

function RVFBodyPanel:largerFits(rec, now)
    if now < (self.nextFit or 0) and self.fitW == self.width and self.fitH == self.height then return self.larger end
    self.nextFit, self.fitW, self.fitH = now + FIT_MS, self.width, self.height
    useTextSize(true)
    self.measuring = true
    local h = self.view == "body" and self:bodyColumn(rec) + fh(FS) + 8 or self:drawImplants(rec)
    self.measuring = false
    self.larger = h <= self.height
    return self.larger
end

function RVFBodyPanel:render()
    local rec = B.Client.get(self.player) or B.newRecord()
    useTextSize(self:largerFits(rec, getTimestampMs()))
    self.hits = {}
    if self.view == "body" then
        self.contentH = self:drawBody(rec) + 10
        return
    end
    if self.figure then self.figure:setVisible(false) end
    self:setStencilRect(0, 0, self.width, self.height)
    self.contentH = self:drawImplants(rec) + 10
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

function RVFBodyPanel:bodyLayout()
    local pad = px(12)
    local lh = fh(FS) + 4
    local top = self:belowTitle(pad)
    local figH = math.max(200, self.height - top - pad - lh)
    local figW = math.min(math.floor(figH * 0.55), math.floor((self.width - pad * 2) * 0.42))
    return pad, top, figW, math.min(figH, math.floor(figW / 0.5))
end

function RVFBodyPanel:drawBody(rec)
    local pad, top, figW, figH = self:bodyLayout()
    self:title("UI_rvfbody_tabBody", pad)
    if not self.figure then
        self.figure = RVFBodyFigure:new(pad, top, figW, figH, self.player)
        self.figure:initialise()
        self:addChild(self.figure)
    end
    local f = self.figure
    f.font = FS
    f:setX(pad); f:setY(top); f:setWidth(figW); f:setHeight(figH)
    f:setVisible(true)
    self:text(getText("UI_rvfbody_figureHelp"), pad, top + figH + 4 + self.scroll, COL.dim)
    local x = pad + figW + px(16)
    self:setStencilRect(x - 4, top - 4, self.width - x - pad + 8, self.height - top - fh(FS) - 8)
    local y = self:bodyColumn(rec)
    self:clearStencilRect()
    return y
end

function RVFBodyPanel:bodyColumn(rec)
    local pad, top, figW = self:bodyLayout()
    local lh = fh(FS) + 4
    local x = pad + figW + px(16)
    local w = self.width - x - pad
    local y = self:heading(getText("UI_rvfbody_slotsHead"), x, top, w)
    local colW = math.floor((w - 8) / 2)
    for i, slotId in ipairs(B.slotOrder) do
        local cx = x + ((i - 1) % 2) * (colW + 8)
        local cy = y + math.floor((i - 1) / 2) * (lh * 2 + 6)
        local st, c = slotState(rec, slotId)
        self:card(cx, cy, colW, lh * 2 + 2, c)
        self:text(getText("UI_rvfbody_slot_" .. slotId), cx + px(10), cy + 2, COL.dim)
        self:text(st, cx + px(10), cy + lh, c)
    end
    y = y + math.ceil(#B.slotOrder / 2) * (lh * 2 + 6) + 8
    local limbs = B.tocLimbs(self.player)
    y = self:drawCapacities(rec, limbs, x, y, w)
    y = self:drawBlood(rec, x, y, w)
    y = self:heading(getText("UI_rvfbody_limbs"), x, y, w)
    if not limbs then return self:para(getText("UI_rvfbody_noToc"), x, y, w, COL.dim) end
    for i, limb in ipairs(B.TOC_LIMBS) do
        local l = limbs[limb]
        local st, c = getText("UI_rvfbody_stateNatural"), COL.natural
        if l.cut and l.prosthesis then
            st, c = getText("UI_rvfbody_stateProsthesis", l.prostType and name(l.prostType) or "?"), COL.cyber
        elseif l.cut then
            st, c = getText("UI_rvfbody_stateMissing"), COL.bad
        end
        local cx = x + ((i - 1) % 2) * (colW + 8)
        local cy = y + math.floor((i - 1) / 2) * lh
        self:box(cx, cy + math.floor((fh(FS) - px(6)) / 2), px(6), px(6), c)
        self:text(getText("UI_rvfbody_limb_" .. limb) .. ": " .. st, cx + px(12), cy, c == COL.natural and COL.dim or c)
    end
    return y + math.ceil(#B.TOC_LIMBS / 2) * lh
end

local function capColour(v)
    if v >= 100 then return COL.cyber end
    if v >= 70 then return COL.elf end
    return COL.bad
end

function RVFBodyPanel:drawBlood(rec, x, y, w)
    y = self:heading(getText("UI_rvfbody_bloodHead"), x, y, w)
    local lh = fh(FS) + 4
    local b = rec.blood or { ml = B.BLOOD_FULL, type = "?" }
    local v = B.bloodPct(rec) * 100
    self:text(getText("UI_rvfbody_bloodLine", b.type, tostring(math.floor(b.ml))), x, y, COL.dim)
    self:lineBar(x + px(200), y, w - px(260), v / 100, capColour(v))
    self:text(pct(v), x + w - px(52), y, capColour(v))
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
    y = self:heading(getText("UI_rvfbody_capacitiesHead"), x, y, w)
    local caps = B.capacities(self.player, rec, limbs)
    local lh = fh(FS) + 4
    local barX = x + px(130)
    local barW = w - px(190)
    for _, cap in ipairs(B.CAPACITIES) do
        local v = caps[cap]
        self:text(getText("UI_rvfbody_cap_" .. cap), x, y, COL.dim)
        self:lineBar(barX, y, barW, v / 150, capColour(v))
        self:box(barX + barW * 100 / 150, y + 3, 1, fh(FS) - 6, COL.natural)
        self:text(pct(v), barX + barW + px(8), y, capColour(v))
        y = y + lh
    end
    return y + 10
end

function RVFBodyPanel:drawLoad(rec, x, y, w)
    local used, cap = B.load(rec, B.tocLimbs(self.player)), B.capacity(self.player)
    local over = used > cap
    y = self:heading(getText("UI_rvfbody_capacityHead"), x, y, w)
    self:text(getText("UI_rvfbody_capacityUsed", tostring(used), tostring(cap)), x + px(10), y, over and COL.bad)
    y = y + fh(FS) + 4
    self:bar(x + px(10), y, w - px(20), cap > 0 and used / cap or 1, over and COL.bad or COL.cyber)
    y = y + px(6) + 6
    if over then
        self:text(getText("UI_rvfbody_capacityOver"), x + px(10), y, COL.bad)
        y = y + fh(FS) + 4
    end
    if (rec.antiRej or 0) > getGameTime():getWorldAgeHours() then
        self:text(getText("UI_rvfbody_antiRejectionOn"), x + px(10), y, COL.bio)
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
        y = self:para(getText("UI_rvfbody_pathChosen", getText("UI_rvfbody_branch_" .. chosen.id)), x, y, w, COL.elf)
        return self:para(getText("UI_rvfbody_branchDesc_" .. chosen.id), x, y, w, COL.dim)
    end
    local canPick = (rec.genes.level or 1) >= 5
    y = self:para(getText(canPick and "UI_rvfbody_pathPick" or "UI_rvfbody_pathAt5"), x, y, w, canPick and COL.elf or COL.dim)
    for _, b in ipairs(h.branches) do
        local label = getText("UI_rvfbody_branch_" .. b.id)
        if canPick then
            local bw = buttonW(label) + px(8)
            self:button(label, x, y, onBranch, b.id)
            y = math.max(y + lh, self:para(getText("UI_rvfbody_branchDesc_" .. b.id), x + bw, y + 3, w - bw, COL.dim)) + 8
        else
            y = self:para(label .. ": " .. getText("UI_rvfbody_branchDesc_" .. b.id), x + px(10), y, w - px(10), COL.dim)
        end
    end
    return y
end

function RVFBodyPanel:heritageFacts(rec, h, g, x, y, w)
    local fx = h.atLevel(g.level, rec.branch)
    y = self:para(getText("UI_rvfbody_elfNow", pct((1 - fx.hungerMul) * 100), pct((1 - fx.panicMul) * 100)), x, y, w, COL.natural)
    y = self:para(getText("UI_rvfbody_born_" .. h.id), x, y, w, COL.dim)
    local calm = B.animalCalm(rec)
    if calm > 0 then
        y = self:para(getText("UI_rvfbody_animalCalm", string.format("%.1f", B.wildCloser(calm))), x, y, w, COL.natural)
    end
    if h.drawback then
        y = self:para(getText("UI_rvfbody_price", getText("UI_rvfbody_drawback_" .. h.drawback)), x, y, w, COL.bad)
    end
    y = self:para(getText(h.noImplants and "UI_rvfbody_noImplants" or "UI_rvfbody_implantsOk"), x, y, w, COL.dim)
    if not h.reverie then return y end
    if rec.reverie then return self:para(getText("UI_rvfbody_inReverie"), x, y + 4, w, COL.elf) end
    self:button(getText("UI_rvfbody_reverie"), x, y + 4, onReverie)
    return y + fh(FS) + 16
end

function RVFBodyPanel:heritageSteps(h, g, x, y, w)
    for _, u in ipairs(h.unlocks) do
        if u[1] <= h.maxLevel then
            local done = g.level >= u[1]
            y = self:para(getText(done and "UI_rvfbody_unlockDone" or "UI_rvfbody_unlockAt", tostring(u[1]), traitLabel(u[2])), x, y, w, done and COL.elf or COL.dim)
        end
    end
    return y + 4
end

function RVFBodyPanel:heritageTrack(rec, h, g, x, y, w)
    local cell, dot = math.floor(w / h.maxLevel), px(12)
    local labels, chosen = {}, B.branchOf(rec)
    for level = 1, h.maxLevel do labels[level] = {} end
    for _, u in ipairs(h.unlocks) do
        if labels[u[1]] then table.insert(labels[u[1]], traitLabel(u[2])) end
    end
    if h.branches then table.insert(labels[5], getText(chosen and "UI_rvfbody_branch_" .. chosen.id or "UI_rvfbody_pathStep")) end
    local mid, bottom = y + fh(FS) + 6 + math.floor(dot / 2), y
    self:box(x + cell / 2, mid - 1, cell * (h.maxLevel - 1), 2, COL.line)
    self:box(x + cell / 2, mid - 1, cell * (g.level - 1), 2, COL.elf)
    for level = 1, h.maxLevel do
        local cx, c = x + cell * (level - 0.5), g.level >= level and COL.elf or COL.dim
        local number = tostring(level)
        self:text(number, cx - getTextManager():MeasureStringX(FS, number) / 2, y, c)
        self:box(cx - dot / 2, mid - dot / 2, dot, dot, g.level >= level and COL.elf or COL.line)
        local ly = mid + dot / 2 + 6
        for _, label in ipairs(labels[level]) do
            for _, line in ipairs(wrap(label, cell - 8)) do
                self:text(line, cx - getTextManager():MeasureStringX(FS, line) / 2, ly, c)
                ly = ly + fh(FS) + 2
            end
        end
        bottom = math.max(bottom, ly)
    end
    return bottom + 12
end

function RVFBodyPanel:drawHeritage(rec, x, y, w)
    local h = B.heritages[rec.heritage]
    local lh = fh(FS) + 4
    if not h then
        local lines = #wrap(getText("UI_rvfbody_humanDesc"), w - px(24))
        local cardH = fh(FM) + lh * lines + 14
        self:card(x, y, w, cardH, COL.natural)
        self:text(getText("UI_rvfbody_human"), x + px(12), y + 5, COL.natural, FM)
        self:para(getText("UI_rvfbody_humanDesc"), x + px(12), y + fh(FM) + 8, w - px(24), COL.dim)
        return y + cardH + 12
    end
    local g = rec.genes or { level = 1, xp = 0 }
    local top, inX, inW = y, x + px(10), w - px(20)
    self:box(x, y, w, 10, { 0.16, 0.14, 0.06 }, 0.9)
    y = y + 8
    self:text(getText("UI_rvfbody_elfLevel", getText("UI_rvfbody_lineage_" .. h.id), tostring(g.level), tostring(h.maxLevel)), inX, y, COL.elf, FM)
    y = y + fh(FM) + 4
    if g.level < h.maxLevel then
        self:bar(inX, y, inW, g.xp / B.levelNeed(g.level), COL.elf)
        y = y + px(10)
        self:text(getText("UI_rvfbody_elfXp", tostring(math.floor(g.xp)), tostring(B.levelNeed(g.level))), inX, y, COL.dim)
        y = y + lh
    end
    if w >= px(700) then
        local half = math.floor((inW - px(24)) / 2)
        y = self:heritageTrack(rec, h, g, inX, y + 6, inW)
        local left = self:heritageFacts(rec, h, g, inX, y, half)
        y = math.max(left, h.branches and self:drawBranches(rec, h, inX + half + px(24), y, half) or y)
    else
        y = self:heritageSteps(h, g, inX, self:heritageFacts(rec, h, g, inX, y, inW), inW)
        if h.branches then y = self:drawBranches(rec, h, inX, y, inW) end
    end
    self:border(x, top, w, y - top + 6, { 0.55, 0.45, 0.18 }, 0.8)
    return y + 14
end

function RVFBodyPanel:installedCard(slotId, e, def, x, y, w)
    local lh = fh(FS) + 4
    local c = def.kind == "bio" and COL.bio or COL.cyber
    local top = y
    local tx = x + px(60)
    local effect = {}
    for _, key in ipairs(B.giftTexts(e.item, e.tier)) do
        for _, line in ipairs(wrap(getText(key), w - px(70))) do table.insert(effect, line) end
    end
    local h = lh * (4 + #effect) + 20 + (e.fault and lh or 0) + (def.kind == "cyber" and lh + 8 or 0)
    self:card(x, y, w, h, c)
    self:icon(e.item, x + px(10), y + 8, px(40))
    self:text(name(e.item), tx, y + 6, c, FM)
    local label = getText("UI_rvfbody_remove")
    self:button(label, x + w - buttonW(label) - 8, y + 6, onRemove, slotId)
    y = y + fh(FM) + 8
    local tier = B.tierOf(def, e.tier)
    self:text(getText("UI_rvfbody_slot_" .. slotId) .. "  |  " .. getText(def.kind == "bio" and "UI_rvfbody_kindBio" or "UI_rvfbody_kindCyber")
        .. "  |  " .. getText("UI_rvfbody_tierLine", getText("UI_rvfbody_tier_" .. tier), pct(B.TIERS[tier].eff * 100)), tx, y, COL.dim)
    y = y + lh
    for _, line in ipairs(effect) do
        self:text(line, tx, y, COL.natural)
        y = y + lh
    end
    y = y + 2
    if e.fault then
        self:text(getText("UI_rvfbody_fault_" .. e.fault), tx, y, COL.bad)
        y = y + lh
    end
    local barW = w - (tx - x) - px(70)
    if def.kind == "bio" then
        self:text(getText("UI_rvfbody_settle", pct(e.settle)), tx, y, COL.dim)
        y = y + lh
        self:bar(tx, y, barW, (e.settle or 0) / 100, COL.bio)
        y = y + px(6) + 4
    else
        if B.needsPower(def) then
            self:text(getText("UI_rvfbody_power", pct(e.power)), tx, y, COL.dim)
            self:lineBar(tx + px(110), y, barW - px(110), (e.power or 0) / 100, COL.cyber)
            y = y + lh
        end
        self:text(getText("UI_rvfbody_condition", pct(e.cond)), tx, y, COL.dim)
        self:lineBar(tx + px(110), y, barW - px(110), (e.cond or 0) / 100, COL.bio)
        y = y + lh + 4
        local bx = tx
        bx = bx + self:button(getText(e.off and "UI_rvfbody_turnOn" or "UI_rvfbody_turnOff"), bx, y, onToggle, slotId) + 6
        local kit = self.player:getInventory():getFirstTypeRecurse(B.REPAIR_KIT_TYPE)
        if not def.legend and kit and kit:getCurrentUsesFloat() > 0 and ((e.cond or 0) < 100 or e.fault) then
            self:button(getText("UI_rvfbody_repair"), bx, y, onRepair, slotId)
        end
        y = y + lh + 4
    end
    return math.max(y + 8, top + h) - top
end

function RVFBodyPanel:drawImplants(rec)
    local pad = px(12)
    local w = self.width - pad * 2
    local lh = fh(FS) + 4
    local y = self:drawHeritage(rec, pad, self:title("UI_rvfbody_tabImplants", pad), w)
    local h0 = B.heritages[rec.heritage]
    if h0 and h0.noImplants and table.isempty(rec.slots) then return y end
    if not (h0 and h0.noImplants) then y = self:drawLoad(rec, pad, y, w) end
    y = self:heading(getText("UI_rvfbody_installedHead"), pad, y, w)
    local cols = w >= px(760) and 2 or 1
    local cw = math.floor((w - (cols - 1) * 10) / cols)
    local any, anyCyber, col, rowH = false, false, 0, 0
    for _, slotId in ipairs(B.slotOrder) do
        local e = rec.slots[slotId]
        local def = e and B.implants[e.item]
        if def then
            any = true
            if B.needsPower(def) then anyCyber = true end
            local ch = self:installedCard(slotId, e, def, pad + col * (cw + 10), y, cw)
            rowH = math.max(rowH, ch)
            col = col + 1
            if col >= cols then
                y, col, rowH = y + rowH + 10, 0, 0
            end
        end
    end
    if col > 0 then y = y + rowH + 10 end
    if not any then
        self:text(getText(h0 and h0.noImplants and "UI_rvfbody_noImplants" or "UI_rvfbody_noneInstalled"), pad, y, COL.dim)
        y = y + lh + 6
    end
    if anyCyber then
        self:button(getText("UI_rvfbody_charge"), pad, y, onCharge)
        y = y + lh + 14
    end
    if h0 and h0.noImplants then return y end
    y = self:heading(getText("UI_rvfbody_catalogue"), pad, y, w)
    local types = {}
    for t in pairs(B.implants) do table.insert(types, t) end
    table.sort(types, function(a, b)
        local oa, ob = B.slots[B.implants[a].slot].order or 0, B.slots[B.implants[b].slot].order or 0
        return oa < ob or (oa == ob and a < b)
    end)
    local inv = self.player:getInventory()
    local gcols = math.max(1, math.floor((w + 10) / px(270)))
    local gw = math.floor((w - (gcols - 1) * 10) / gcols)
    local gh = lh * 4 + 10
    for i, t in ipairs(types) do
        local def = B.implants[t]
        local c = def.kind == "bio" and COL.bio or COL.cyber
        local gx = pad + ((i - 1) % gcols) * (gw + 10)
        local gy = y + math.floor((i - 1) / gcols) * (gh + 10)
        self:card(gx, gy, gw, gh, c)
        self:icon(t, gx + px(10), gy + 8, px(32))
        local tx = gx + px(50)
        self:text(name(t), tx, gy + 4, c)
        local tag = getText("UI_rvfbody_slot_" .. def.slot) .. "  |  " .. getText(def.kind == "bio" and "UI_rvfbody_kindBio" or "UI_rvfbody_kindCyber")
        if inv:containsTypeRecurse((t:gsub("^RVFBody%.", ""))) then tag = tag .. "  |  " .. getText("UI_rvfbody_carried") end
        self:text(tag, tx, gy + 4 + lh, COL.dim)
        local lines = wrap(getText("UI_rvfbody_fx_" .. t:gsub("^RVFBody%.", "")), gw - px(60))
        for k = 1, math.min(2, #lines) do
            self:text(lines[k] .. ((k == 2 and #lines > 2) and "..." or ""), tx, gy + 4 + lh * (k + 1), COL.natural)
        end
    end
    return y + math.ceil(#types / gcols) * (gh + 10)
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

local function worst(...)
    local level = math.max(...)
    return level >= 3 and "bad" or level > 0
end

function UI.bodyBadge(player)
    local rec = B.Client.get(player)
    if not rec then return false end
    local levels = B.Moodles.levels(player, rec)
    return worst(levels.RVFBloodLoss, levels.RVFConcussion, rec.organs and not table.isempty(rec.organs) and 1 or 0)
end

function UI.implantBadge(player)
    local rec = B.Client.get(player)
    if not rec then return false end
    for _, e in pairs(rec.slots) do
        if e.fault then return "bad" end
    end
    local levels = B.Moodles.levels(player, rec)
    local rejection = levels.RVFRejection
    return worst(levels.RVFLowPower, levels.RVFOverload, rejection > 1 and rejection or 0)
end

local function registerTabs()
    if type(RVFUI) ~= "table" or type(RVFUI.registerTab) ~= "function" then return end
    RVFUI.registerTab({ id = "body", title = getText("UI_rvfbody_tabBody"), order = 20, host = "health", create = makeTab("body"), badge = UI.bodyBadge,
        layout = function(panel, w, h) panel:setWidth(w) panel:setHeight(h) end })
    RVFUI.registerTab({ id = "implants", title = getText("UI_rvfbody_tabImplants"), order = 25, host = "health", create = makeTab("implants"), badge = UI.implantBadge,
        layout = function(panel, w, h) panel:setWidth(w) panel:setHeight(h) end })
end

registerTabs()
