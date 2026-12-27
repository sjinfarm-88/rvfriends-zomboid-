require "ISUI/ISPanel"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"
require "RVFUI/Float"
require "RVFUI/Wounds"
require "RVFUI/Scroll"
require "RVFUI/Figure"
require "RVFUI/HealthBoard"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
local Wounds = UI.Wounds
local Figure = UI.Figure
if UI.Health then return end

local Health = {}
UI.Health = Health

local READ_MS = 500
local DOUBLE_MS = 450
local STARTS = { step = true, need = true, all = true }
local SAMPLE_MS = 2000
local TREND_MS = 60000
local MIN_TREND_MS = 10000
local NO_SPLINT = { [6] = true, [7] = true, [8] = true }
local SPLINT_WOOD = { Plank = true, TreeBranch2 = true, WoodenStick2 = true, TreeBranch = true, WoodenStick = true }
Health.RED, Health.YELLOW, Health.GREEN = "red", "yellow", "green"
local TAB = "health"
local WOUNDS = "wounds"
local WOUNDS_PAGE = { id = WOUNDS, title = "Wounds" }
Health.lastPage = WOUNDS

local function px(v) return math.floor(v * Theme.scale() + 0.5) end

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or nil
end

local function yes(f)
    local ok, v = pcall(f)
    return ok and v == true
end

local function stat(player, name)
    return num(function() return player:getStats():get(CharacterStat[name]) end)
end

function Health.vitals(player)
    local bd = player:getBodyDamage()
    return {
        health = num(function() return bd:getHealth() end) or 100,
        pain = stat(player, "PAIN"),
        temperature = stat(player, "TEMPERATURE"),
        sickness = stat(player, "SICKNESS"),
        bleeding = num(function() return bd:getNumPartsBleeding() end) or 0,
    }
end

Health.track = { playMs = 0, lastMs = nil, nextSample = 0, samples = {} }

function Health.sample(player, now, paused)
    local t = Health.track
    if t.lastMs and not paused then t.playMs = t.playMs + math.min(now - t.lastMs, 5000) end
    t.lastMs = now
    if paused or t.playMs < t.nextSample then return end
    t.nextSample = t.playMs + SAMPLE_MS
    table.insert(t.samples, { at = t.playMs, v = Health.vitals(player) })
    while #t.samples > 2 and t.samples[2].at <= t.playMs - TREND_MS do table.remove(t.samples, 1) end
end

function Health.perMinute(key)
    local t = Health.track
    local first, last = t.samples[1], t.samples[#t.samples]
    if not first or not last or last.at - first.at < MIN_TREND_MS then return nil end
    local a, b = first.v[key], last.v[key]
    if not a or not b then return nil end
    return (b - a) / ((last.at - first.at) / 60000)
end

local HEALING = { "getScratchTime", "getCutTime", "getDeepWoundTime", "getBurnTime", "getFractureTime", "getBiteTime" }
local MIN_HEAL_HOURS = 0.25
Health.healing = {}

function Health.sampleHealing(player)
    local hours = getGameTime():getWorldAgeHours()
    local list = player:getBodyDamage():getBodyParts()
    for i = 0, list:size() - 1 do
        local bp, longest = list:get(i), 0
        for _, name in ipairs(HEALING) do longest = math.max(longest, bp[name](bp)) end
        local h = Health.healing[i]
        if longest <= 0 then
            Health.healing[i] = nil
        elseif not h or longest > h.now + 0.001 then
            Health.healing[i] = { from = longest, at = hours, now = longest, hours = 0 }
        else
            h.now, h.hours = longest, hours - h.at
        end
    end
end

function Health.hoursLeft(index)
    local h = Health.healing[index]
    if not h or h.hours < MIN_HEAL_HOURS or h.from <= h.now then return nil end
    return h.now * h.hours / (h.from - h.now)
end

function Health.arrow(key, deadband)
    local rate = Health.perMinute(key)
    if not rate or math.abs(rate) < (deadband or 0.2) then return "" end
    return rate > 0 and " up" or " down"
end

function Health.timeLeft(health, rate)
    if not rate or rate > -0.05 or health <= 0 then return nil end
    return health / -rate
end

function Health.minutesText(minutes)
    if minutes < 1 then return "under a minute" end
    if minutes < 90 then return "about " .. math.floor(minutes + 0.5) .. " min" end
    return "about " .. string.format("%.1f", minutes / 60) .. " h"
end

local function tagged(item, name)
    return ItemTag ~= nil and ItemTag[name] ~= nil and yes(function() return item:hasTag(ItemTag[name]) end)
end

function Health.classify(item, kits)
    local t = item:getType()
    local power = num(function() return item:getBandagePower() end) or 0
    local function add(kit) kits[kit] = kits[kit] or {}; table.insert(kits[kit], item) end
    if power > 0 then add(t:find("Dirty", 1, true) and "dirty" or "bandage") end
    if power >= 2 then add("burnwash") end
    if t == "SutureNeedle" then add("suture") end
    if t == "Needle" or tagged(item, "SEWING_NEEDLE") then add("needle") end
    if (t == "Thread" or tagged(item, "THREAD")) and (num(function() return item:getCurrentUsesFloat() end) or 0) >= 0 then add("thread") end
    if tagged(item, "REMOVE_GLASS") or t == "SutureNeedleHolder" or t == "Tweezers" then add("glass") end
    if tagged(item, "REMOVE_BULLET") or t == "Tweezers" or t == "SutureNeedleHolder" then add("bullet") end
    if t == "Splint" then add("splint") end
    if SPLINT_WOOD[t] then add("wood") end
    if t == "RippedSheets" then add("sheet") end
    local fc = yes(function() return item:hasComponent(ComponentType.FluidContainer) end) and item:getFluidContainer()
    if fc then
        local amount = num(function() return fc:getAmount() end) or 0
        local alcohol = num(function() return fc:getProperties():getAlcohol() end) or 0
        if amount > 0.15 and alcohol / amount + 0.001 >= 0.4 then add("alcohol") end
    elseif yes(function() return item:IsDrainable() end) and num(function() return item:getAlcoholPower() end) == 4.0 then
        add("alcohol")
    end
end

local MEDICAL = "FirstAid"
local SHOWN_KITS = { "bandage", "dirty", "suture", "needle", "thread", "glass", "bullet", "splint", "alcohol" }

function Health.noteMedical(item, kits)
    local shown = item:getDisplayCategory() == MEDICAL
    for _, kit in ipairs(SHOWN_KITS) do
        local list = kits[kit]
        shown = shown or (list ~= nil and list[#list] == item)
    end
    if not shown then return end
    kits.things = kits.things or {}
    local kind = item:getFullType()
    for _, thing in ipairs(kits.things) do
        if thing.kind == kind then
            thing.count = thing.count + 1
            return
        end
    end
    kits.things[#kits.things + 1] = { kind = kind, item = item, name = item:getDisplayName(), count = 1 }
end

local function betterBandage(a, b)
    if a.sterile ~= b.sterile then return a.sterile end
    if a.power ~= b.power then return a.power > b.power end
    return a.order < b.order
end

function Health.bestFirst(list)
    if not list or #list < 2 then return end
    local ranked = {}
    for i, item in ipairs(list) do
        ranked[i] = { item = item, order = i, sterile = yes(function() return item:isAlcoholic() end),
            power = num(function() return item:getBandagePower() end) or 0 }
    end
    table.sort(ranked, betterBandage)
    for i, entry in ipairs(ranked) do list[i] = entry.item end
end

function Health.carried(player)
    local kits = {}
    local ok, containers = pcall(ISInventoryPaneContextMenu.getContainers, player)
    if not ok or not containers then containers = nil end
    local seen = {}
    local function scan(container)
        if not container or seen[container] then return end
        seen[container] = true
        local items = container:getItems()
        for i = 0, items:size() - 1 do
            local item = items:get(i)
            if yes(function() return item:IsInventoryContainer() end) then
                scan(item:getInventory())
            else
                pcall(Health.classify, item, kits)
                Health.noteMedical(item, kits)
            end
        end
    end
    if containers then
        for i = 0, containers:size() - 1 do scan(containers:get(i)) end
    else
        scan(player:getInventory())
    end
    Health.bestFirst(kits.bandage)
    Health.bestFirst(kits.burnwash)
    return kits
end

local function count(kits, kit) return kits[kit] and #kits[kit] or 0 end

local function itemNames(list)
    local names, seen = {}, {}
    for _, item in ipairs(list or {}) do
        local n = item:getDisplayName()
        if not seen[n] then
            seen[n] = true
            names[#names + 1] = n
        end
    end
    return table.concat(names, ", ")
end

local function takesOff(action) return action.label == getText("ContextMenu_Remove_Bandage") end
local function unstitches(action) return action.label == getText("ContextMenu_Remove_Stitch") end
local function byHand(action) return action.args ~= nil and action.args[2] == "Hands" end
local function splints(item)
    return function(action) return action.args ~= nil and action.args[3] == item:getFullType() end
end

local OPEN_WOUNDS = { "scratched", "isCut", "bitten", "isDeepWounded", "bleeding", "haveGlass", "haveBullet" }

function Health.openWound(bp)
    for _, name in ipairs(OPEN_WOUNDS) do if yes(function() return bp[name](bp) end) then return true end end
    return (num(function() return bp:getBurnTime() end) or 0) > 0
end

function Health.needs(bp, kits, doctor)
    local out = {}
    local function ready(icon, label, items, pick)
        out[#out + 1] = { icon = icon, label = label, items = items, have = true, menu = pick ~= nil or nil, pick = pick, what = itemNames(items) }
        return out[#out]
    end
    local function lacking(icon, label, missing)
        out[#out + 1] = { icon = icon, label = label, have = false, missing = missing }
    end
    local covered = yes(function() return bp:bandaged() end)
    local closed = Wounds.stitchesOut(bp, doctor or 0)
    if closed and not covered then
        ready("SutureNeedle", "Take out the stitches", {}, unstitches).what = "the wound has closed"
    end
    local onlyDirty = count(kits, "bandage") == 0 and count(kits, "dirty") > 0
    if covered then
        local inside = {}
        if yes(function() return bp:haveGlass() end) then inside[#inside + 1] = "glass" end
        if yes(function() return bp:haveBullet() end) then inside[#inside + 1] = "a bullet" end
        if #inside > 0 then
            ready("Bandage", "Take the bandage off first", {}, takesOff).what = table.concat(inside, " and ") .. " inside"
        elseif closed or Wounds.healed(bp) then
            ready("Bandage", "Take the bandage off", {}, takesOff).what = closed and "the stitches can come out" or "it has healed under it"
        elseif yes(function() return bp:isBandageDirty() end) or (num(function() return bp:getBandageLife() end) or 1) <= 0 then
            if count(kits, "bandage") > 0 then ready("BandageDirty", "Change the dirty bandage", { kits.bandage[1] }, takesOff)
            elseif onlyDirty then lacking("BandageDirty", "Change the dirty bandage", "only dirty ones carried, wash or sterilize one first")
            else lacking("BandageDirty", "Change the dirty bandage", "no clean bandage carried") end
        end
        return out
    end
    local glass = yes(function() return bp:haveGlass() end)
    if glass then
        if count(kits, "glass") > 0 then ready("Tweezers", "Remove the glass", { kits.glass[1] })
        else ready("Tweezers", "Remove the glass by hand (tweezers are safer)", {}, byHand).byHand = true end
    end
    if yes(function() return bp:haveBullet() end) then
        if count(kits, "bullet") > 0 then ready("Tweezers", "Remove the bullet", { kits.bullet[1] })
        else lacking("Tweezers", "Remove the bullet", "needs tweezers or a suture needle holder") end
    end
    local fracture = (num(function() return bp:getFractureTime() end) or 0) > 0
    local wounded = Wounds.stitches(bp) == "fresh" or yes(function() return bp:HasInjury() end) and (not fracture or Health.openWound(bp))
    if wounded and (num(function() return bp:getAlcoholLevel() end) or 0) <= 0 then
        if count(kits, "alcohol") > 0 then ready("Alcohol", "Disinfect", { kits.alcohol[1] })
        else lacking("Alcohol", "Disinfect", "needs alcohol or disinfectant") end
    end
    if yes(function() return bp:isDeepWounded() end) and not yes(function() return bp:stitched() end) and not glass then
        if count(kits, "suture") > 0 then ready("SutureNeedle", "Stitch the deep wound", { kits.suture[1] })
        elseif count(kits, "needle") > 0 and count(kits, "thread") > 0 then ready("SutureNeedle", "Stitch the deep wound", { kits.needle[1], kits.thread[1] })
        else lacking("SutureNeedle", "Stitch the deep wound", "needs a needle and thread, or a suture needle") end
    elseif glass and yes(function() return bp:isDeepWounded() end) then
        lacking("SutureNeedle", "Stitch the deep wound", "once the glass is out")
        out[#out].later = true
    end
    if fracture and (num(function() return bp:getSplintFactor() end) or 0) <= 0 and not NO_SPLINT[Health.partIndex(bp)] then
        if count(kits, "splint") > 0 then ready("Splint", "Splint the fracture", { kits.splint[1] }, splints(kits.splint[1]))
        elseif count(kits, "wood") > 0 and count(kits, "sheet") > 0 then ready("Splint", "Splint the fracture", { kits.wood[1], kits.sheet[1] }, splints(kits.wood[1]))
        else lacking("Splint", "Splint the fracture", "needs a splint, or wood and ripped sheets") end
    end
    if yes(function() return bp:isNeedBurnWash() end) then
        if count(kits, "burnwash") > 0 then ready("Bandage", "Clean the burn", { kits.burnwash[1] })
        elseif count(kits, "bandage") + count(kits, "dirty") > 0 then lacking("Bandage", "Clean the burn", "needs a bandage or a clean rag, the ones carried are too small or dirty")
        else lacking("Bandage", "Clean the burn", "needs a bandage or a clean rag") end
    end
    if wounded then
        if count(kits, "bandage") > 0 then
            ready("Bandage", "Bandage it", { kits.bandage[1] }).count = count(kits, "bandage")
        elseif onlyDirty then
            ready("BandageDirty", "Bandage it with a dirty one", { kits.dirty[1] }).caution = "more likely to infect, change it for a clean one soon"
        else
            lacking("Bandage", "Bandage it", "needs a bandage or a rag")
        end
    end
    return out
end

function Health.partIndex(bp)
    local ok, i = pcall(function() return BodyPartType.ToIndex(bp:getType()) end)
    if ok and type(i) == "number" then return i end
    return bp.index or -1
end

Health.infectedShown = Wounds.infectedShown

function Health.triage(wounds)
    local worst, open = 0, false
    for _, w in ipairs(wounds) do
        if w.care then
            open = true
            worst = math.max(worst, w.weight)
        end
    end
    if not open then return Health.GREEN end
    return worst >= 0.9 and Health.RED or Health.YELLOW
end

function Health.read(player)
    local doctor = Wounds.doctorLevel(player)
    local kits = Health.carried(player)
    local list = player:getBodyDamage():getBodyParts()
    local cards, parts = {}, {}
    for i = 0, list:size() - 1 do
        local bp = list:get(i)
        local wounds = Wounds.partWounds(bp, doctor)
        if #wounds > 0 then
            local texts = {}
            for _, w in ipairs(wounds) do texts[#texts + 1] = w.text end
            local okN, name = pcall(function() return BodyPartType.getDisplayName(bp:getType()) end)
            local card = { index = i, bp = bp, name = okN and name or ("part " .. i), text = table.concat(texts, ", "),
                broken = (num(function() return bp:getFractureTime() end) or 0) > 0, hoursLeft = Health.hoursLeft(i),
                triage = Health.triage(wounds), bleeding = yes(function() return bp:bleeding() end), needs = Health.needs(bp, kits, doctor) }
            cards[#cards + 1] = card
            parts[i] = card.triage
        end
    end
    local rank = { red = 1, yellow = 2, green = 3 }
    table.sort(cards, function(a, b)
        if a.triage ~= b.triage then return rank[a.triage] < rank[b.triage] end
        if a.bleeding ~= b.bleeding then return a.bleeding end
        return a.index < b.index
    end)
    return { cards = cards, parts = parts, kits = kits, vitals = Health.vitals(player), doctor = doctor }
end

function Health.healthView(player)
    local info = getPlayerInfoPanel and getPlayerInfoPanel(player:getPlayerNum())
    local view = info and info.healthView
    if view then view.doctorLevel = player:getPerkLevel(Perks.Doctor) end
    return view
end

function Health.treat(player, bp, items)
    local view = Health.healthView(player)
    if not view or not items then return false end
    local ok, err = pcall(view.dropItemsOnBodyPart, view, bp, items)
    if not ok then UI.log("treatment failed: " .. tostring(err)) end
    return ok
end

function Health.hubMenu(player, bp)
    local Harvest = ViewpointUI and ViewpointUI.Util and ViewpointUI.Util.Harvest
    local view = Health.healthView(player)
    if not Harvest or not view then return nil end
    local pn = player:getPlayerNum()
    local ok, actions = pcall(Harvest.run, pn, function()
        view:doBodyPartContextMenu(bp, 0, 0)
        return getPlayerContextMenu(pn)
    end)
    return ok and actions or nil
end

function Health.start(player, card, need)
    if not need.pick then return Health.treat(player, card.bp, need.items) end
    for _, action in ipairs(Health.hubMenu(player, card.bp) or {}) do
        if action.enabled and need.pick(action) then
            action.run()
            return true
        end
    end
    return false
end

local function busy(player)
    local queue = ISTimedActionQueue.getTimedActionQueue(player)
    return queue ~= nil and queue.queue[1] ~= nil
end
Health.busy = busy

function Health.nextStep(card)
    for _, need in ipairs(card and card.needs or {}) do
        if need.have and not need.caution then return need end
    end
end

function Health.treatAll(index) Health.all = { index = index } end

local SETTLE_MS = 1500

-- A step still wanted a while after it ran was broken off, by moving or by a fight: then the rest is not started
function Health.continueAll(player)
    local all, now = Health.all, getTimestampMs()
    if not all then return end
    if busy(player) then all.idle = nil return end
    all.idle = all.idle or now
    local card
    for _, one in ipairs(Health.read(player).cards) do if one.index == all.index then card = one end end
    local need = Health.nextStep(card)
    if need and need.label == all.last and now - all.idle < SETTLE_MS then return end
    if not need or need.label == all.last or not Health.start(player, card, need) then
        Health.all = nil
        return
    end
    all.last, all.idle = need.label, nil
end

function Health.openMenu(panel, player, bp, x, y, title)
    if panel.rvf and panel.rvf.host == "hub" and panel.rvf.openMenu then
        local actions = Health.hubMenu(player, bp)
        if actions and #actions > 0 then panel.rvf.openMenu(x, y, title, actions) end
        return
    end
    local view = Health.healthView(player)
    if not view then return end
    pcall(view.doBodyPartContextMenu, view, bp, getMouseX() - view:getAbsoluteX(), getMouseY() - view:getAbsoluteY())
end

local FILE = "RVFUI_health.txt"
Health.look = "new"

function Health.setLook(look)
    Health.look = look
    UI.Float.writeLines(FILE, { "look=" .. look })
end

Events.OnGameStart.Add(function()
    local kv = UI.Float.pairsOf(UI.Float.readLines(FILE))
    if kv.look == "plain" then Health.look = "plain" end
end)

local TRIAGE_COLOUR = {
    red = { r = 0.92, g = 0.33, b = 0.27 },
    yellow = { r = 0.92, g = 0.70, b = 0.25 },
    green = { r = 0.45, g = 0.80, b = 0.40 },
}
local TRIAGE_TEXT = { red = "Treat now", yellow = "Treat soon", green = "Treated" }
Health.colours, Health.triageText = TRIAGE_COLOUR, TRIAGE_TEXT
local UNHURT = { r = 0.32, g = 0.30, b = 0.28 }

local Panel = ISPanel:derive("RVFUIHealth")
Health.Panel = Panel

function Panel:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.background = false
    o.data = { cards = {}, parts = {}, kits = {}, vitals = {} }
    o.scroll = 0
    o.hits = {}
    o.nextRead = 0
    o.fontH = Theme.fontHeight()
    o.pageId = WOUNDS
    o.pagePanels = {}
    o.badges = {}
    return o
end

function Panel:rebuild()
    if not self.player or self.player:isDead() then return end
    local ok, data = pcall(Health.read, self.player)
    self.failed = not ok
    if ok then self.data = data else UI.log("health read failed: " .. tostring(data)) end
    self.female = yes(function() return self.player:isFemale() end)
    self.badges = self:readBadges()
    self.nextRead = getTimestampMs() + READ_MS
end

function Panel:readBadges()
    local badges = {}
    for _, card in ipairs(self.data.cards) do
        if card.triage == Health.RED then badges[WOUNDS] = "bad" end
    end
    for _, def in ipairs(UI.pagesOf(TAB)) do
        if type(def.badge) == "function" then badges[def.id] = UI.guard("badge " .. def.id, def.badge, self.player) end
    end
    return badges
end

function Panel:refresh()
    if not self:getIsVisible() then return end
    if getTimestampMs() >= self.nextRead then self:rebuild() end
    if not self:hasPage(self.pageId) then return self:setPage(WOUNDS) end
    local page = self.pagePanels[self.pageId]
    if page then UI.call(UI.byId[self.pageId], "refresh", page) end
end

function Panel:pages()
    local list = { WOUNDS_PAGE }
    for _, def in ipairs(UI.pagesOf(TAB)) do
        if UI.isShown(def, self.player) then list[#list + 1] = def end
    end
    return list
end

function Panel:hasPage(id)
    for _, page in ipairs(self:pages()) do
        if page.id == id then return true end
    end
    return false
end

function Panel:board()
    return Health.look == "new" and not UI.stopped[UI.HealthBoard.WHAT] and UI.HealthBoard.fits(self)
end

function Panel:stripHeight()
    return #self:pages() > 1 and self.fontH + 16 or 0
end

function Panel:pageRect()
    local top = self:board() and UI.HealthBoard.headHeight() or self.fontH + 14 + self:stripHeight()
    return 0, top, self.width, math.max(0, self.height - top)
end

function Panel:pagePanel(def)
    local page = self.pagePanels[def.id]
    if page then return page end
    local x, y, w, h = self:pageRect()
    page = UI.buildPanel(def, self.player, x, y, w, h)
    if not page then return nil end
    page.rvf = { host = "page", hostId = TAB, player = self.player }
    self:addChild(page)
    page:setVisible(false)
    if self.rvf and self.rvf.guardChild then self.rvf.guardChild(page) end
    self.pagePanels[def.id] = page
    return page
end

function Panel:leavePage()
    local page = self.pagePanels[self.pageId]
    if page and page:getIsVisible() then
        UI.call(UI.byId[self.pageId], "onHide", page)
        page:setVisible(false)
    end
end

function Panel:setPage(id)
    if not self:hasPage(id) then id = WOUNDS end
    self:leavePage()
    local def = id ~= WOUNDS and UI.byId[id]
    local page = def and self:pagePanel(def)
    self.pageId = page and id or WOUNDS
    Health.lastPage = self.pageId
    if not page then return end
    UI.resizePanel(def, page, self:pageRect())
    page:setVisible(true)
    UI.call(def, "onShow", page)
    UI.call(def, "refresh", page)
end

function Panel:onShow(args)
    self:rebuild()
    local want = args and args.page
    if not self:hasPage(want) then
        want = (self.data.vitals.bleeding or 0) > 0 and WOUNDS or Health.lastPage
    end
    self:setPage(want)
end

function Panel:onHide() self:leavePage() end

function Panel:layout()
    local x, y, w, h = self:pageRect()
    for id, page in pairs(self.pagePanels) do UI.resizePanel(UI.byId[id], page, x, y, w, h) end
end

function Panel:hit(kind, x, y, w, h, data)
    table.insert(self.hits, { kind = kind, x = x, y = y, w = w, h = h, data = data })
end

function Panel:hitAt(x, y)
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then return h end
    end
    return nil
end

function Panel:vitalChip(text, x, y, c)
    local w = Theme.textWidth(text) + 16
    self:drawRect(x, y, w, self.fontH + 8, 0.9, C.row.r, C.row.g, C.row.b)
    Theme.text(self, text, x + 8, y + 4, c or C.text)
    return w + 6
end

function Panel:drawVitals(y)
    local v = self.data.vitals or {}
    local x = 0
    local rate = Health.perMinute("health")
    local hc = (v.health or 100) < 50 and C.warn or ((v.health or 100) < 80 and C.accent or C.good)
    x = x + self:vitalChip("Health " .. math.floor((v.health or 100) + 0.5) .. Health.arrow("health"), x, y, hc)
    if v.pain then x = x + self:vitalChip("Pain " .. math.floor(v.pain + 0.5) .. Health.arrow("pain", 1), x, y, v.pain > 50 and C.warn or C.text) end
    if v.temperature then
        local tc = (v.temperature >= 38 or v.temperature <= 35.5) and C.warn or C.text
        x = x + self:vitalChip("Temp " .. Theme.temperature(v.temperature) .. Health.arrow("temperature", 0.05), x, y, tc)
    end
    if v.sickness and v.sickness > 0.05 then
        x = x + self:vitalChip("Sick " .. math.floor(v.sickness * 100 + 0.5) .. "%" .. Health.arrow("sickness", 0.01), x, y, C.accent)
    end
    if (v.bleeding or 0) > 0 then
        local left = Health.timeLeft(v.health or 100, rate)
        local text = "Bleeding " .. v.bleeding .. (left and (", " .. Health.minutesText(left) .. " left at this rate") or "")
        x = x + self:vitalChip(text, x, y, C.warn)
    end
    return self.fontH + 14
end

function Panel:drawBadge(badge, x, y, size)
    local c = badge == "bad" and C.warn or C.amber
    local disc = Theme.texture(Theme.tex.disc)
    if disc then
        self:drawTextureScaled(disc, x, y, size, size, 1, c.r, c.g, c.b)
    else
        self:drawRect(x, y, size, size, 1, c.r, c.g, c.b)
    end
end

function Panel:drawPages(y)
    local pages = self:pages()
    if #pages < 2 then return end
    local h = self.fontH + 10
    local dot = math.floor(self.fontH / 2)
    local mx, my = self:getMouseX(), self:getMouseY()
    self:drawRect(0, y + h - 1, self.width, 1, 0.08, 1, 1, 1)
    local x = 0
    for _, page in ipairs(pages) do
        local badge = self.badges[page.id]
        local w = Theme.textWidth(page.title) + 24 + (badge and dot + 8 or 0)
        local on = page.id == self.pageId
        if on then
            self:drawRect(x, y, w, h, 0.14, C.amber.r, C.amber.g, C.amber.b)
            self:drawRect(x, y + h - px(2), w, px(2), 1, C.amber.r, C.amber.g, C.amber.b)
        elseif mx >= x and mx < x + w and my >= y and my < y + h then
            self:drawRect(x, y, w, h, 0.06, 1, 1, 1)
        end
        Theme.text(self, page.title, x + 12, y + 5, on and C.text or C.dim)
        if badge then self:drawBadge(badge, x + w - 12 - dot, y + math.floor((h - dot) / 2), dot) end
        self:hit("page", x, y, w, h, page.id)
        x = x + w + 4
    end
end

function Panel:drawFigure(x, y, w, h)
    local f = Figure.place(self.female, x, y, w, h)
    self.figure = f
    local over = Figure.partAt(f, self:getMouseX(), self:getMouseY())
    local pulse = 0.6 + 0.4 * math.abs(math.sin(getTimestampMs() / 250))
    Figure.draw(self, f, function(i)
        local tri = self.data.parts[i]
        if not tri then return UNHURT, self.selected == i and 1 or 0.5 end
        return TRIAGE_COLOUR[tri], (tri == "red" and self.selected ~= i) and pulse or (self.selected == i and 1 or 0.9)
    end, over)
    if over then Theme.text(self, Figure.partName(over), x, f.y + f.h + 4, C.text) end
    self:hit("figure", f.x, f.y, f.w, f.h)
end

function Panel:cardHeight(card)
    return (self.fontH + 2) * (2 + #card.needs) + 10
end

function Panel:drawCard(card, x, y, w)
    local h = self:cardHeight(card)
    local c = TRIAGE_COLOUR[card.triage]
    local sel = self.selected == card.index
    self:drawRect(x, y, w, h - 4, sel and 0.9 or 0.6, C.row.r, C.row.g, C.row.b)
    self:drawRect(x, y, 4, h - 4, 1, c.r, c.g, c.b)
    self:hit("card", x, y, w, h - 4, card)
    local ty = y + 4
    Theme.text(self, card.name, x + 12, ty, C.text)
    Theme.textRight(self, TRIAGE_TEXT[card.triage], x + w - 8, ty, c)
    ty = ty + self.fontH + 2
    Theme.text(self, Theme.fit(card.text, w - 24), x + 12, ty, C.dim)
    ty = ty + self.fontH + 2
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, need in ipairs(card.needs) do
        local label
        local col
        if need.caution then
            label = "! " .. need.label .. ": " .. need.what .. " (" .. need.caution .. ")"
            col = C.accent
        elseif need.have then
            label = "+ " .. need.label .. (need.what ~= "" and (": " .. need.what) or "") .. (need.count and need.count > 1 and (" (" .. need.count .. " carried)") or "")
            col = C.good
        else
            label = "- " .. need.label .. (need.missing and (": " .. need.missing) or "")
            col = C.warn
        end
        local over = need.have and mx >= x and mx < x + w and my >= ty and my < ty + self.fontH + 2
        if over then self:drawRect(x + 8, ty, w - 16, self.fontH + 2, 0.5, C.select.r, C.select.g, C.select.b) end
        Theme.text(self, Theme.fit(label, w - 24), x + 12, ty, col)
        if need.have then self:hit("need", x, ty, w, self.fontH + 2, { card = card, need = need }) end
        ty = ty + self.fontH + 2
    end
    return h
end

function Panel:prerender()
    if self:board() then UI.HealthBoard.back(self) end
end

function Panel:render()
    self.hits = {}
    self.bar = nil
    if self:board() then
        UI.guard(UI.HealthBoard.WHAT, UI.HealthBoard.draw, self)
        if UI.stopped[UI.HealthBoard.WHAT] then
            self:clearStencilRect()
            self:layout()
        end
        return
    end
    self:drawLookButton()
    self:drawPages(self:drawVitals(0))
    local _, top = self:pageRect()
    if self.pageId == WOUNDS then self:drawWounds(top) end
end

function Panel:drawWounds(top)
    local footerH = self.fontH + 6
    local bodyH = self.height - top - footerH
    local figW = math.min(math.floor(self.width * 0.28), math.floor(bodyH * Figure.W / Figure.H))
    Theme.panel(self, Theme.tex.inner, 0, top, figW + 12, bodyH, 0.9)
    self:drawFigure(6, top + 6, figW, bodyH - self.fontH - 16)
    local lx = figW + 20
    local lw = self.width - lx
    Theme.panel(self, Theme.tex.inner, lx, top, lw, bodyH, 0.9)
    local total = 0
    for _, card in ipairs(self.data.cards) do total = total + self:cardHeight(card) end
    self.scroll = math.max(0, math.min(self.scroll, total - (bodyH - 12)))
    self:setStencilRect(lx, top + 6, lw, bodyH - 12)
    local y = top + 6 - self.scroll
    for _, card in ipairs(self.data.cards) do
        y = y + self:drawCard(card, lx + 6, y, lw - 12)
    end
    self:clearStencilRect()
    self.bar = { x = lx + lw - UI.Scroll.WIDTH - 1, y = top + 6, h = bodyH - 12, content = total, scroll = self.scroll }
    UI.Scroll.draw(self, self.bar, self.barGrab ~= nil)
    if #self.data.cards == 0 then
        Theme.text(self, self.failed and "Your health could not be read" or "No injuries", lx + 14, top + 12, self.failed and C.warn or C.good)
    end
    local hint = "Click a green or orange line to treat it. Right-click a part or card for every treatment the game offers"
    Theme.hint(self, hint, 0, self.height - footerH + 4, self.width)
end

function Panel:partFromFigure(x, y)
    if self:board() then return UI.Mannequin.partAt(self.mannequin, x, y) end
    return Figure.partAt(self.figure, x, y)
end

function Panel:bodyPart(index)
    local ok, bp = pcall(function() return self.player:getBodyDamage():getBodyParts():get(index) end)
    return ok and bp or nil
end

function Panel:drawLookButton()
    if not UI.HealthBoard.fits(self) then return end
    local w = Theme.textWidth("RVF layout") + 20
    self:drawRect(self.width - w, 0, w, self.fontH + 8, 0.9, C.row.r, C.row.g, C.row.b)
    Theme.text(self, "RVF layout", self.width - w + 10, 4, C.dim)
    self:hit("look", self.width - w, 0, w, self.fontH + 8, "new")
end

function Panel:setLook(look)
    Health.setLook(look)
    self:layout()
end

function Panel:startStep(card, need, x, y)
    self.selected, self.nextRead = card.index, 0
    if not Health.start(self.player, card, need) then Health.openMenu(self, self.player, card.bp, x, y, card.name) end
end

function Panel:onMouseUp(x, y)
    local thing = self.dragged
    self.dragged = nil
    local h = thing and self:hitAt(x, y)
    if not h then return true end
    local card
    if h.kind == "card" then card = h.data end
    local index = h.kind == "figure" and self:partFromFigure(x, y) or card and card.index
    if h.kind == "thing" and h.data == thing then index = self.selected end
    local bp = index and self:bodyPart(index)
    if not bp then return true end
    self.selected, self.nextRead = index, 0
    Health.treat(self.player, bp, { thing.item })
    return true
end

function Panel:onMouseUpOutside() self.dragged = nil end

function Panel:secondPress(x, y)
    local now, last = getTimestampMs(), self.started
    self.started = { at = now, x = x, y = y }
    return last ~= nil and now - last.at < DOUBLE_MS and math.abs(x - last.x) + math.abs(y - last.y) < px(8)
end

function Panel:onMouseDown(x, y)
    local h = self:hitAt(x, y)
    self.dragged = nil
    if not h or STARTS[h.kind] and self:secondPress(x, y) then return true end
    if h.kind == "look" then
        self:setLook(h.data)
    elseif h.kind == "thing" then
        self.dragged = h.data
    elseif h.kind == "step" then
        self:startStep(h.data.card, h.data.need, x, y)
    elseif h.kind == "all" then
        if Health.all then Health.all = nil else Health.treatAll(h.data) end
    elseif h.kind == "page" then
        self:setPage(h.data)
    elseif h.kind == "need" then
        local need, card = h.data.need, h.data.card
        self.selected = card.index
        if need.menu then
            Health.openMenu(self, self.player, card.bp, x, y, card.name)
        elseif Health.treat(self.player, card.bp, need.items) then
            self.nextRead = 0
        end
    elseif h.kind == "card" then
        self.selected = h.data.index
    elseif h.kind == "figure" then
        self.selected = self:partFromFigure(x, y)
    end
    return true
end

function Panel:onRightMouseUp(x, y)
    if self.pageId ~= WOUNDS then return false end
    local h = self:hitAt(x, y)
    if not h then return true end
    local index = (h.kind == "card" and h.data.index) or (h.kind == "need" and h.data.card.index)
        or (h.kind == "figure" and self:partFromFigure(x, y)) or nil
    local bp = index and self:bodyPart(index)
    if not bp then return true end
    self.selected = index
    local okN, name = pcall(function() return BodyPartType.getDisplayName(bp:getType()) end)
    Health.openMenu(self, self.player, bp, x, y, okN and name or nil)
    return true
end

function Panel:onMouseWheel(del)
    if self.pageId ~= WOUNDS then return false end
    self.scroll = self.scroll + del * (self.fontH + 2) * 3
    return true
end

UI.Scroll.listPanel(Panel)

local nextTick = 0
function Health.onTick()
    local now = getTimestampMs()
    if now < nextTick then return end
    nextTick = now + 1000
    local player = getSpecificPlayer(0)
    if not player or player:isDead() then return end
    pcall(Health.sample, player, now, isGamePaused and isGamePaused() == true)
    UI.guard("healing times", Health.sampleHealing, player)
    UI.guard("treating in order", Health.continueAll, player)
end

Events.OnTick.Add(Health.onTick)

UI.registerTab({
    id = TAB,
    title = "Health",
    order = 45,
    icon = "media/ui/Moodles/32/Status_InjuredMinor.png",
    create = function(player, x, y, w, h) return Panel:new(x, y, w, h, player) end,
    layout = function(panel) panel:layout() end,
    onShow = function(panel, args) panel:onShow(args) end,
    onHide = function(panel) panel:onHide() end,
    refresh = function(panel) panel:refresh() end,
})

return Health
