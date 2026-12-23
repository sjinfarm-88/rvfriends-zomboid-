require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "ISUI/ISUI3DModel"
require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Sections"
require "RVFCreator/Start"
require "RVFCreator/Body"
require "RVFCreator/Tones"
require "RVFCreator/Height"
require "RVFCreator/History"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local S = C.Sections
local col = C.color
local T = C.text

local Screen = ISPanel:derive("RVFCreatorScreen")
C.Screen = Screen

local sz = D.px
local BAR, RAIL, PAD, CARD, SB = 58, 214, 14, 140, 10
local COUNT_MS = 250
local TRY_DELAY = 120
local LIVE_MAX = 18
local LIVE_PER_FRAME = 3
local LIVE_CAMERA = { zoom = 17, y = -0.88 }

Screen.CAMERA = {
    full = { zoom = 0, y = 0 },
    torso = { zoom = 5, y = -0.45 },
    face = { zoom = 11, y = -0.85 },
    legs = { zoom = 5, y = 0.1 },
    feet = { zoom = 9, y = 0.45 },
}

Screen.POSES = {
    { id = "idle", label = "Stand" }, { id = "walk", label = "Walk", event = "EventWalk" }, { id = "run", label = "Run", event = "EventRun" },
    { id = "sneak", label = "Sneak", ext = 201 }, { id = "crouch", label = "Crouch", ext = 202 }, { id = "aim", label = "Aim", ext = 203 },
    { id = "wave", label = "Wave", ext = 211, once = true }, { id = "salute", label = "Salute", ext = 212, once = true },
    { id = "shrug", label = "Shrug", ext = 213, once = true }, { id = "thumbsup", label = "Thumbs up", ext = 214, once = true },
    { id = "clap", label = "Clap", ext = 215, once = true },
}

local SLOT_CAMERA = {
    { "hat", "face" }, { "mask", "face" }, { "eye", "face" }, { "ear", "face" }, { "nose", "face" }, { "neck", "face" },
    { "scarf", "face" }, { "shoe", "feet" }, { "sock", "feet" }, { "pant", "legs" }, { "skirt", "legs" }, { "leg", "legs" },
    { "bottom", "legs" }, { "belt", "legs" },
}

function Screen.slotCamera(loc)
    local key = tostring(loc or ""):lower()
    for _, pair in ipairs(SLOT_CAMERA) do
        if key:find(pair[1], 1, true) then return pair[2] end
    end
    return "torso"
end

local function title(def)
    return T(def.title, def.fallback)
end

function Screen.topInset(width)
    local mods = getActivatedMods()
    if not mods:contains("ZombieBuddy") and not mods:contains("\\ZombieBuddy") then return 0 end
    local line = getTextManager():getFontHeight(UIFont.Small)
    local lines = 1 + math.ceil(64 * 26 * line * 0.38 / math.max(width, 800))
    return math.min(line * lines + 8, 140)
end

function Screen.resize()
    BAR, RAIL, PAD, CARD, SB = sz(58), sz(214), sz(14), sz(140), sz(10)
end

function Screen.open()
    local ms = MainScreen.instance
    D.setSize()
    Screen.resize()
    M.prepare()
    C.Start.reset()
    C.Body.reset()
    C.Body.apply()
    C.Face.reset()
    C.Tones.reset()
    C.Height.reset()
    C.History.reset()
    if Screen.instance then Screen.instance:close() end
    local host = M.inGame() and CoopCharacterCreation.instance or ms
    local top = Screen.topInset(host:getWidth())
    local o = Screen:new(0, top, host:getWidth(), host:getHeight() - top)
    o:initialise()
    o:instantiate()
    host:addChild(o)
    o:bringToTop()
    Screen.instance = o
    Screen.takeKeys(host)
    o:selectStep(S.steps[1])
    C.logWindow("full creator", true)
end

function Screen:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.scroll = 0
    o.rows = {}
    o.search = ""
    o.turnAccum = 0
    o.zoom = 0
    o.camera = "full"
    o:setAnchorRight(true)
    o:setAnchorBottom(true)
    return o
end

function Screen:createChildren()
    local screen = self
    self.avatar = ISUI3DModel:new(0, 0, 10, 10)
    self:addChild(self.avatar)
    self.avatar:setState("idle")
    self.avatar:setDirection(IsoDirections.S)
    self.avatar:setIsometric(false)
    self.avatar:setDoRandomExtAnimations(true)
    self.avatar:setSurvivorDesc(MainScreen.instance.desc)
    self.avatar.onMouseDown = function(_, x)
        local spot = screen:spotAt(screen:getMouseX(), screen:getMouseY())
        if spot then
            spot.click()
            return true
        end
        screen.turning = x
        return true
    end
    self.avatar.onMouseMove = function(_, dx) screen:turn(dx) end
    self.avatar.onMouseMoveOutside = function(_, dx) screen:turn(dx) end
    self.avatar.onMouseUp = function() screen.turning = nil; return true end
    self.avatar.onMouseUpOutside = function() screen.turning = nil end
    self.avatar.onMouseWheel = function(_, del) screen:zoomBy(-del); return true end

    self.searchBox = ISTextEntryBox:new("", 0, 0, 10, sz(26))
    self.searchBox.font = D.FONT_SMALL
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox:setClearButton(true)
    self.searchBox.onTextChange = function(box) screen.search = box:getInternalText() or ""; screen.scroll = 0; screen:rebuild() end
    self:addChild(self.searchBox)

    self.firstBox = ISTextEntryBox:new("", 0, 0, 10, sz(26))
    self.firstBox.font = D.FONT_SMALL
    self.lastBox = ISTextEntryBox:new("", 0, 0, 10, sz(26))
    self.lastBox.font = D.FONT_SMALL
    for _, box in ipairs({ self.firstBox, self.lastBox }) do
        box:initialise()
        box:instantiate()
        box.onTextChange = function() screen:readNames() end
        self:addChild(box)
    end
    self:syncNames()
end

function Screen:syncNames()
    if not self.firstBox then return end
    local first, last = M.name()
    self.firstBox:setText(first or "")
    self.lastBox:setText(last or "")
end

function Screen:liveTile(tile, x, y, w, h)
    local lx, ly, lw, lh = self:listArea()
    if y < ly or y + h > ly + lh or x < lx or x + w > lx + lw then return end
    table.insert(self.liveSeen, { tile = tile, x = x, y = y, w = w, h = h })
end

function Screen:newLiveModel()
    local screen = self
    local m = ISUI3DModel:new(0, 0, 10, 10)
    self:addChild(m)
    m:setState("idle")
    m:setDirection(IsoDirections.S)
    m:setIsometric(false)
    m:setDoRandomExtAnimations(false)
    m:setSurvivorDesc(MainScreen.instance.desc)
    m:setZoom(LIVE_CAMERA.zoom)
    m:setYOffset(LIVE_CAMERA.y)
    m.onMouseDown = function() return screen:onMouseDown(screen:getMouseX(), screen:getMouseY()) end
    m.onRightMouseDown = function() return screen:onRightMouseDown(screen:getMouseX(), screen:getMouseY()) end
    m.onMouseWheel = function(_, del) return screen:onMouseWheel(del) end
    m:setVisible(false)
    return m
end

function Screen:dressLive(m, live)
    local hv = MainScreen.instance.desc:getHumanVisual()
    local hair, beard = hv:getHairModel(), hv:getBeardModel()
    local ok, err = pcall(function()
        if live.kind == "beard" then hv:setBeardModel(live.id) else hv:setHairModel(live.id) end
        m:setSurvivorDesc(MainScreen.instance.desc)
    end)
    hv:setHairModel(hair)
    hv:setBeardModel(beard)
    if not ok then C.log("style tile failed: " .. tostring(err)) end
    m.stale = false
end

function Screen:hideLive()
    for _, m in ipairs(self.livePool or {}) do
        m.liveKey = nil
        m:setVisible(false)
    end
end

function Screen:placeLive()
    self.livePool = self.livePool or {}
    local wanted, byKey, seen = {}, {}, {}
    for _, e in ipairs(self.liveSeen or {}) do
        if #wanted >= LIVE_MAX then break end
        local base = e.tile.live.kind .. ":" .. e.tile.live.id
        seen[base] = (seen[base] or 0) + 1
        local key = base .. "#" .. seen[base]
        e.key = key
        wanted[key] = e
        table.insert(wanted, e)
    end
    for _, m in ipairs(self.livePool) do
        if m.liveKey and wanted[m.liveKey] then
            byKey[m.liveKey] = m
        else
            m.liveKey = nil
            m:setVisible(false)
        end
    end
    local budget = LIVE_PER_FRAME
    for _, e in ipairs(wanted) do
        local m = byKey[e.key]
        if not m and budget > 0 then
            for _, free in ipairs(self.livePool) do
                if not free.liveKey then m = free break end
            end
            if not m and #self.livePool < LIVE_MAX then
                m = self:newLiveModel()
                table.insert(self.livePool, m)
            end
            if m then
                self:dressLive(m, e.tile.live)
                m.liveKey = e.key
                budget = budget - 1
            end
        elseif m and m.stale and budget > 0 then
            self:dressLive(m, e.tile.live)
            budget = budget - 1
        end
        if m and m.liveKey == e.key then
            m:setX(e.x)
            m:setY(e.y)
            m:setWidth(e.w)
            m:setHeight(e.h)
            m:setVisible(true)
        end
    end
end

function Screen:fullName()
    local first, last = M.name()
    return (((first or "") .. " " .. (last or "")):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Screen:readNames()
    M.setName(self.firstBox:getInternalText(), self.lastBox:getInternalText())
end

function Screen:geometry()
    local w, h = self.width, self.height
    local side = math.max(sz(440), math.floor(w * 0.34))
    local stage = { x = RAIL, y = BAR, w = w - RAIL - side, h = h - BAR }
    local panel = { x = w - side, y = BAR, w = side, h = h - BAR }
    return stage, panel
end

function Screen:tabsY()
    local _, panel = self:geometry()
    return panel.y + PAD + D.height(D.FONT_LARGE) + sz(8)
end

function Screen:layout()
    local stage, panel = self:geometry()
    local ah = stage.h - sz(120)
    local aw = math.min(stage.w - sz(20), math.floor(ah / 1.7))
    self.avatar:setX(stage.x + (stage.w - aw) / 2)
    self.avatar:setY(stage.y + sz(56))
    self.avatar:setWidth(aw)
    self.avatar:setHeight(ah)
    local top = self:tabsY()
    if not self.drawer and #(self.tabs or {}) > 1 then top = top + D.height(D.FONT_SMALL) + sz(18) end
    local inner = panel.w - 2 * PAD
    self.searchBox:setX(panel.x + PAD)
    self.searchBox:setY(top)
    self.searchBox:setWidth(inner)
    local half = math.floor((inner - sz(8)) / 2)
    self.firstBox:setX(panel.x + PAD)
    self.firstBox:setY(top + sz(4))
    self.firstBox:setWidth(half)
    self.lastBox:setX(panel.x + PAD + half + sz(8))
    self.lastBox:setY(top + sz(4))
    self.lastBox:setWidth(half)
    local tab = self.tab
    self.listTop = top
    if tab and not self.drawer and tab.search then self.listTop = top + sz(36) end
    self.searchBox:setVisible(tab ~= nil and not self.drawer and tab.search == true)
    local names = tab ~= nil and not self.drawer and tab.names == true
    self.firstBox:setVisible(names)
    self.lastBox:setVisible(names)
    self:measure()
end

function Screen:onResize()
    ISPanel.onResize(self)
    self:layout()
end

function Screen:setCamera(name)
    local cam = Screen.CAMERA[name] or Screen.CAMERA.full
    self.camera = name
    self.zoom = cam.zoom
    self.cameraY = cam.y
    self.avatar:setZoom(cam.zoom)
    self.avatar:setYOffset(cam.y)
end

local GL_SCALE = math.sqrt(2048)

function Screen:spotXY(at)
    local a = self.avatar
    local y = self.cameraY or 0
    if math.abs(y) < 0.0001 then y = -0.5 end
    local ppu = a.height / (2 * (25 - (self.zoom or 0)) / GL_SCALE)
    return a.x + a.width / 2 + at[1] * ppu, a.y + a.height / 2 - (at[2] + y) * ppu
end

function Screen:spotsVisible()
    return self.spots ~= nil and #self.spots > 0 and self.avatar:getDirection() == IsoDirections.S
end

function Screen:spotAt(mx, my)
    if not self:spotsVisible() then return nil end
    local best, bd = nil, sz(20) * sz(20)
    for _, spot in ipairs(self.spots) do
        local sx, sy = self:spotXY(spot.at)
        local d = (mx - sx) ^ 2 + (my - sy) ^ 2
        if d < bd then best, bd = spot, d end
    end
    return best
end

function Screen:drawSpots()
    if not self:spotsVisible() then return end
    local hot = self:spotAt(self:getMouseX(), self:getMouseY())
    local a = self.avatar
    for _, spot in ipairs(self.spots) do
        local sx, sy = self:spotXY(spot.at)
        if sx >= a.x and sx <= a.x + a.width and sy >= a.y and sy <= a.y + a.height then
        local r = (spot == hot or spot.on) and sz(9) or sz(6)
        local c = spot.colour or (spot.on and col.accent or col.text)
        D.rect(self, sx - r - 1, sy - r - 1, r * 2 + 2, r * 2 + 2, col.bg, 0.8)
        D.rect(self, sx - r, sy - r, r * 2, r * 2, c, spot.on and 1 or 0.75)
        if spot.on then D.border(self, sx - r - sz(4), sy - r - sz(4), r * 2 + sz(8), r * 2 + sz(8), col.accent) end
        if spot == hot or spot.on then
            local tw = D.width(D.FONT_SMALL, spot.label) + sz(12)
            local lx = spot.at[1] < 0 and sx - r - sz(8) - tw or sx + r + sz(8)
            D.rect(self, lx, sy - sz(9), tw, sz(18), col.panel, 0.9)
            D.text(self, spot.label, lx + sz(6), sy - sz(8), spot == hot and col.text or col.dim)
        end
        end
    end
end

function Screen:zoomBy(step)
    self.zoom = math.max(0, math.min(14, self.zoom + step))
    self.cameraY = -0.85 * self.zoom / 11
    self.avatar:setZoom(self.zoom)
    self.avatar:setYOffset(self.cameraY)
end

function Screen:setPose(id)
    local pose
    for _, p in ipairs(Screen.POSES) do
        if p.id == id then pose = p end
    end
    if not pose then return end
    self.pose = pose.once and "idle" or pose.id
    local steps = { "EventWalk", "EventIdle" }
    if pose.event then steps = { "EventIdle", pose.event } end
    if pose.ext then table.insert(steps, { ext = pose.ext }) end
    self.avatar:setDoRandomExtAnimations(pose.id == "idle" or pose.once == true)
    self.poseSteps = steps
    self.poseWait = 0
end

function Screen:stepPose()
    if not self.poseSteps or #self.poseSteps == 0 then return end
    self.poseWait = (self.poseWait or 0) - 1
    if self.poseWait > 0 then return end
    local step = table.remove(self.poseSteps, 1)
    if type(step) == "table" then
        self.avatar:setVariable("Ext", step.ext)
        self.avatar:reportEvent("EventDoExt")
    else
        self.avatar:reportEvent(step)
    end
    self.poseWait = 2
end

function Screen:poseRects()
    local cams = self:cameraRects()
    local stage = self:geometry()
    local list = {}
    local total = 0
    for _, p in ipairs(Screen.POSES) do
        local label = T("UI_RVFCreator_pose_" .. p.id, p.label)
        local w = D.width(D.FONT_SMALL, label) + sz(16)
        table.insert(list, { id = p.id, label = label, w = w, h = D.height(D.FONT_SMALL) + 8 })
        total = total + w + sz(4)
    end
    local x = stage.x + math.max(sz(6), (stage.w - total) / 2)
    local y = cams[1].y + cams[1].h + sz(6)
    for _, r in ipairs(list) do
        if x + r.w > stage.x + stage.w - sz(6) then
            x = stage.x + sz(6)
            y = y + r.h + sz(4)
        end
        r.x, r.y = x, y
        x = x + r.w + sz(4)
    end
    return list
end

function Screen:resetView()
    self:endTry()
    self:hideLive()
    self.scroll = 0
    self.clothingSlot = nil
    self.clothingRegion = nil
    self.injuryPart = nil
    self.pendingDelete = nil
    self.idleCard = nil
    self.search = ""
    self.searchBox:setText("")
end

function Screen:selectStep(step, tab)
    self:resetView()
    self.drawer = false
    self.step = step
    self.tabs = S.visibleTabs(step)
    self.tab = tab or self.tabs[1]
    self:setCamera(self.tab.camera or step.camera or "full")
    self:layout()
    self:rebuild()
end

function Screen:selectTab(tab)
    self:resetView()
    self.tab = tab
    self:setCamera(tab.camera or self.step.camera or "full")
    if tab.spots then self.avatar:setDirection(IsoDirections.S) end
    self:layout()
    self:rebuild()
end

function Screen:toggleDrawer()
    self:resetView()
    self.drawer = not self.drawer
    self:layout()
    self:rebuild()
end

function Screen:current()
    return self.drawer and S.drawer or self.tab
end

function Screen:rebuild()
    if not self.trying then C.History.record() end
    self.idleCard = nil
    local def = self:current()
    local ok, rows = pcall(def.build, self)
    if not ok then
        C.log("page " .. def.id .. " failed: " .. tostring(rows))
        rows = {}
    end
    self.rows = rows
    self.spots = nil
    if def.spots then
        local okSpots, spots = pcall(def.spots, self)
        if okSpots then self.spots = spots else C.log("spots " .. def.id .. " failed: " .. tostring(spots)) end
    end
    self.hover = nil
    self:measure()
end

function Screen:measure()
    local _, _, w = self:listArea()
    local total = 0
    for _, r in ipairs(self.rows or {}) do
        if r.measure then r.h = r.measure(w) end
        total = total + (r.h or 0)
    end
    self.contentHeight = total
    self:clampScroll()
end

function Screen:maxScroll()
    local _, _, _, lh = self:listArea()
    return math.max(0, (self.contentHeight or 0) - lh)
end

function Screen:clampScroll()
    self.scroll = math.max(0, math.min(self:maxScroll(), self.scroll or 0))
end

function Screen:refresh()
    self.avatar:setSurvivorDesc(MainScreen.instance.desc)
end

function Screen:changed()
    self.trying = nil
    self.countCache = nil
    for _, m in ipairs(self.livePool or {}) do m.stale = true end
    C.Tones.fit()
    if (C.Face.get("age") or 0) > S.ageMax() then C.Face.setDetail("age", S.ageMax()) end
    C.Body.apply()
    C.Face.apply()
    C.Height.preview(self.avatar)
    self:refresh()
    local tabs = self.step and S.visibleTabs(self.step) or {}
    if #tabs ~= #(self.tabs or {}) then
        self.tabs = tabs
        local still = false
        for _, t in ipairs(tabs) do if t == self.tab then still = true end end
        if not still then self.tab = tabs[1] end
        self:layout()
    end
    self:rebuild()
end

function Screen:flash(text, good)
    self.message = { text = text, good = good, until_ = getTimestampMs() + 4000 }
end

function Screen:turn(dx)
    if not self.turning then return end
    self.turnAccum = self.turnAccum + (dx or 0)
    while math.abs(self.turnAccum) >= sz(24) do
        local dir = self.avatar:getDirection()
        if self.turnAccum > 0 then
            self.avatar:setDirection(dir:RotLeft())
            self.turnAccum = self.turnAccum - sz(24)
        else
            self.avatar:setDirection(dir:RotRight())
            self.turnAccum = self.turnAccum + sz(24)
        end
    end
end

function Screen:listArea()
    local _, panel = self:geometry()
    local top = self.listTop or self:tabsY()
    return panel.x + PAD, top, panel.w - 2 * PAD - SB - sz(6), panel.y + panel.h - top - CARD - PAD
end

function Screen:rowAt(mx, my)
    local lx, ly, lw, lh = self:listArea()
    if not D.inside(mx, my, lx, ly, lw, lh) then return nil end
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if my >= y and my < y + r.h then return r, mx - lx, my - y, lw end
        y = y + r.h
    end
end

function Screen:targetAt(mx, my)
    local row, rx, ry, rw = self:rowAt(mx, my)
    if row and row.hit then return row.hit(rx, ry, rw), row end
    return nil, row
end

function Screen:startTry(target)
    if self.tryFailed == target.key then return end
    local ok, revert = pcall(target.tryOn)
    if not ok then
        self.tryFailed = target.key
        C.log("try-on failed: " .. tostring(revert))
        return
    end
    if revert then
        self.trying = { key = target.key, revert = revert, label = target.label }
        self:refresh()
    end
end

function Screen:endTry()
    local t = self.trying
    if not t then return end
    self.trying = nil
    local ok, err = pcall(t.revert)
    if not ok then C.log("try-on undo failed: " .. tostring(err)) end
    self:refresh()
end

function Screen:update()
    if ISPanel.update then ISPanel.update(self) end
    if C.Body.retry() then self:refresh() end
    self:stepPose()
    local target = self:targetAt(self:getMouseX(), self:getMouseY())
    self.hover = target
    local key = target and target.tryOn and target.key or nil
    local now = getTimestampMs()
    if key ~= self.wantKey then
        self.wantKey = key
        self.wantSince = now
    end
    if self.trying and self.trying.key ~= key then self:endTry() end
    if key and not self.trying and now - (self.wantSince or now) >= TRY_DELAY then self:startTry(target) end
end

function Screen:barButtons()
    local w = self.width
    local h = BAR - sz(18)
    return {
        play = { x = w - sz(150), y = sz(9), w = sz(138), h = h },
        random = { x = w - sz(280), y = sz(9), w = sz(120), h = h },
        saved = { x = w - sz(450), y = sz(9), w = sz(160), h = h },
        back = { x = w - sz(550), y = sz(9), w = sz(90), h = h },
        redo = { x = w - sz(630), y = sz(9), w = sz(70), h = h },
        undo = { x = w - sz(710), y = sz(9), w = sz(70), h = h },
    }
end

function Screen:history(step)
    self:endTry()
    local moved = step < 0 and C.History.undo() or step > 0 and C.History.redo()
    if not moved then return end
    C.History.busy = true
    self:syncNames()
    self:changed()
    C.History.busy = false
    C.History.sync()
end

function Screen:resetStep()
    local group = self.step and self.step.id
    if self.drawer or not group or group == "review" then return end
    self:endTry()
    C.History.resetGroup(group)
    self:syncNames()
    self:changed()
    self:flash(T("UI_RVFCreator_resetDone", "%1 is back to how it was when you opened the creator. Undo brings your changes back.", title(self.step)), true)
end

function Screen:resetRect()
    if self.drawer or not self.step or self.step.id == "review" then return nil end
    local _, panel = self:geometry()
    local label = T("UI_RVFCreator_resetStep", "Reset step")
    local w = D.width(D.FONT_SMALL, label) + sz(20)
    return { x = panel.x + panel.w - PAD - w, y = panel.y + PAD + sz(2), w = w, h = D.height(D.FONT_SMALL) + sz(10), label = label }
end

function Screen:railRects()
    local out = {}
    local y = BAR + PAD
    local rh = D.height(D.FONT_MEDIUM) + D.height(D.FONT_SMALL) + sz(18)
    for i, s in ipairs(S.steps) do
        table.insert(out, { x = PAD - sz(4), y = y, w = RAIL - 2 * PAD + sz(8), h = rh, step = s, n = i })
        y = y + rh + sz(6)
    end
    return out
end

function Screen:tabRects()
    local out = {}
    if self.drawer or #(self.tabs or {}) < 2 then return out end
    local _, panel = self:geometry()
    local x = panel.x + PAD
    local y = self:tabsY()
    for _, tab in ipairs(self.tabs) do
        local w = D.width(D.FONT_SMALL, title(tab)) + sz(22)
        table.insert(out, { x = x, y = y, w = w, h = D.height(D.FONT_SMALL) + sz(10), tab = tab })
        x = x + w + sz(6)
    end
    return out
end

function Screen:cameraRects()
    local stage = self:geometry()
    local list = { { id = "full", label = T("UI_RVFCreator_camFull", "Full body") }, { id = "torso", label = T("UI_RVFCreator_camTorso", "Torso") },
        { id = "face", label = T("UI_RVFCreator_camFace", "Face") }, { id = "left", label = "<" }, { id = "right", label = ">" } }
    local total = 0
    for _, c in ipairs(list) do
        c.w = D.width(D.FONT_SMALL, c.label) + sz(20)
        total = total + c.w + sz(6)
    end
    local x = stage.x + (stage.w - total) / 2
    for _, c in ipairs(list) do
        c.x, c.y, c.h = x, stage.y + sz(14), D.height(D.FONT_SMALL) + sz(10)
        x = x + c.w + sz(6)
    end
    return list
end

function Screen:drawBar(mx, my)
    D.rect(self, 0, 0, self.width, BAR, col.panel)
    D.rect(self, 0, BAR - 1, self.width, 1, col.line)
    D.text(self, "RVF Creator", PAD + sz(4), (BAR - D.height(D.FONT_LARGE)) / 2, col.accent, D.FONT_LARGE)
    local first, last = M.name()
    local x = RAIL + sz(10)
    local name = (first or "") .. " " .. (last or "")
    D.text(self, name, x, (BAR - D.height(D.FONT_LARGE)) / 2, col.text, D.FONT_LARGE)
    x = x + D.width(D.FONT_LARGE, name) + sz(16)
    local h = M.heritage()
    local p = M.profession()
    local cy = (BAR - D.height(D.FONT_SMALL) - sz(10)) / 2
    if h then x = x + D.chip(self, x, cy, h.name, h.id ~= "human") + sz(6) end
    if p then D.chip(self, x, cy, p:getUIName(), false) end

    local b = self:barButtons()
    local points = self:pointsNow()
    local px = b.undo.x - sz(14)
    local pv = tostring(points)
    local pw = D.width(D.FONT_LARGE, pv) + D.width(D.FONT_SMALL, T("UI_RVFCreator_points", "Points left")) + sz(30)
    D.rect(self, px - pw, sz(9), pw, BAR - sz(18), col.row)
    D.border(self, px - pw, sz(9), pw, BAR - sz(18), points >= 0 and col.line or col.bad)
    D.text(self, T("UI_RVFCreator_points", "Points left"), px - pw + sz(10), (BAR - D.height(D.FONT_SMALL)) / 2, col.dim)
    D.textRight(self, pv, px - sz(10), (BAR - D.height(D.FONT_LARGE)) / 2, points >= 0 and col.good or col.bad, D.FONT_LARGE)

    D.button(self, b.back.x, b.back.y, b.back.w, b.back.h, T("UI_RVFCreator_back", "Back"), D.inside(mx, my, b.back.x, b.back.y, b.back.w, b.back.h))
    for _, k in ipairs({ "undo", "redo" }) do
        local r = b[k]
        local can = k == "undo" and C.History.canUndo() or k == "redo" and C.History.canRedo()
        if can then
            D.button(self, r.x, r.y, r.w, r.h, T("UI_RVFCreator_" .. k, k == "undo" and "Undo" or "Redo"), D.inside(mx, my, r.x, r.y, r.w, r.h))
        else
            D.rect(self, r.x, r.y, r.w, r.h, col.row)
            D.textCentre(self, T("UI_RVFCreator_" .. k, k == "undo" and "Undo" or "Redo"), r.x + r.w / 2, r.y + (r.h - D.height(D.FONT_SMALL)) / 2, col.faint)
        end
    end
    local savedLabel = T("UI_RVFCreator_presets", "Saved characters")
    D.button(self, b.saved.x, b.saved.y, b.saved.w, b.saved.h, savedLabel, self.drawer or D.inside(mx, my, b.saved.x, b.saved.y, b.saved.w, b.saved.h))
    if self.drawer then D.border(self, b.saved.x, b.saved.y, b.saved.w, b.saved.h, col.accent) end
    D.button(self, b.random.x, b.random.y, b.random.w - sz(26), b.random.h, T("UI_RVFCreator_random", "Randomise"), D.inside(mx, my, b.random.x, b.random.y, b.random.w - sz(26), b.random.h))
    local lockHot = self.lockMenu or D.inside(mx, my, b.random.x + b.random.w - sz(26), b.random.y, sz(26), b.random.h)
    D.button(self, b.random.x + b.random.w - sz(24), b.random.y, sz(24), b.random.h, "v", lockHot)
    local kept = 0
    for _ in pairs(self.locks or {}) do kept = kept + 1 end
    if kept > 0 then D.rect(self, b.random.x + b.random.w - sz(8), b.random.y + sz(3), sz(5), sz(5), col.accent) end
    if points >= 0 then
        D.button(self, b.play.x, b.play.y, b.play.w, b.play.h, T("UI_RVFCreator_play", "Play"), D.inside(mx, my, b.play.x, b.play.y, b.play.w, b.play.h), true)
    else
        D.button(self, b.play.x, b.play.y, b.play.w, b.play.h, T("UI_RVFCreator_overBudget", "Too many points"), false)
    end
end

function Screen:counts()
    local now = getTimestampMs()
    local c = self.countCache
    if c and now - c.at < COUNT_MS then return c end
    c = { at = now, points = M.points(), status = {} }
    self.countCache = c
    return c
end

function Screen:pointsNow()
    return self:counts().points
end

function Screen:railStatus(step)
    local c = self:counts()
    if c.status[step] == nil then
        local ok, status = pcall(step.status)
        c.status[step] = ok and status or ""
    end
    return c.status[step]
end

function Screen:drawRail(mx, my)
    D.rect(self, 0, BAR, RAIL, self.height - BAR, col.panel)
    D.rect(self, RAIL - 1, BAR, 1, self.height - BAR, col.line)
    for _, r in ipairs(self:railRects()) do
        local on = r.step == self.step and not self.drawer
        local hot = D.inside(mx, my, r.x, r.y, r.w, r.h)
        if on or hot then D.rect(self, r.x, r.y, r.w, r.h, on and col.select or col.rowHover) end
        if on then D.rect(self, r.x, r.y, sz(3), r.h, col.accent) end
        local cx = r.x + sz(12)
        D.rect(self, cx, r.y + sz(10), sz(24), sz(24), on and col.accent or col.row)
        D.border(self, cx, r.y + sz(10), sz(24), sz(24), on and col.accent or col.line)
        D.textCentre(self, tostring(r.n), cx + sz(12), r.y + sz(10) + (sz(24) - D.height(D.FONT_SMALL)) / 2, on and col.ink or col.dim)
        D.text(self, title(r.step), cx + sz(34), r.y + sz(6), on and col.text or col.dim, D.FONT_MEDIUM)
        local status = self:railStatus(r.step)
        if status and status ~= "" then
            D.text(self, D.fit(status, D.FONT_SMALL, r.w - sz(52)), cx + sz(34), r.y + sz(8) + D.height(D.FONT_MEDIUM), col.faint)
        end
    end
end

function Screen:drawStage(mx, my)
    local stage = self:geometry()
    for _, c in ipairs(self:cameraRects()) do
        D.chip(self, c.x, c.y, c.label, c.id == self.camera, D.inside(mx, my, c.x, c.y, c.w, c.h))
    end
    for _, r in ipairs(self:poseRects()) do
        D.chip(self, r.x, r.y, r.label, r.id == (self.pose or "idle"), D.inside(mx, my, r.x, r.y, r.w, r.h))
    end
    D.textCentre(self, T("UI_RVFCreator_drag", "Drag to turn, scroll to zoom"), stage.x + stage.w / 2, stage.y + stage.h - sz(28), col.faint)
end

function Screen:drawPanelHead(mx, my)
    local _, panel = self:geometry()
    D.rect(self, panel.x, panel.y, panel.w, panel.h, col.panel)
    D.rect(self, panel.x, panel.y, 1, panel.h, col.line)
    local heading = self.drawer and title(S.drawer) or title(self.step)
    D.text(self, heading, panel.x + PAD, panel.y + PAD, col.text, D.FONT_LARGE)
    for _, r in ipairs(self:tabRects()) do
        D.chip(self, r.x, r.y, title(r.tab), r.tab == self.tab, D.inside(mx, my, r.x, r.y, r.w, r.h))
    end
    local rr = self:resetRect()
    if rr then D.chip(self, rr.x, rr.y, rr.label, false, D.inside(mx, my, rr.x, rr.y, rr.w, rr.h)) end
end

function Screen:prerender()
    local mx, my = self:getMouseX(), self:getMouseY()
    D.rect(self, 0, 0, self.width, self.height, col.bg, 0.97)
    self:drawBar(mx, my)
    self:drawRail(mx, my)
    self:drawStage(mx, my)
    self:drawPanelHead(mx, my)
end

function Screen:scrollThumb()
    local lx, ly, lw, lh = self:listArea()
    local content = self.contentHeight or 0
    if content <= lh then return nil end
    local th = math.max(sz(30), lh * lh / content)
    local ty = ly + (lh - th) * (self.scroll / self:maxScroll())
    return lx + lw + sz(6), ty, SB, th, ly, lh
end

function Screen:drawCard(x, y, w, h)
    D.rect(self, x, y, w, h, col.row)
    D.border(self, x, y, w, h, col.line)
    local card = self.hover and self.hover.card or self.idleCard
    if self.message and getTimestampMs() < self.message.until_ then
        local lines = D.wrap(self.message.text, D.FONT_SMALL, w - sz(20))
        D.rect(self, x, y, w, #lines * D.height(D.FONT_SMALL) + sz(12), self.message.good and { r = 0.12, g = 0.25, b = 0.12 } or { r = 0.32, g = 0.10, b = 0.08 })
        for i, l in ipairs(lines) do D.text(self, l, x + sz(10), y + sz(6) + (i - 1) * D.height(D.FONT_SMALL), col.text) end
        return
    end
    if not card then
        D.text(self, T("UI_RVFCreator_pointAt", "Point at anything to see what it gives you and what it costs."), x + sz(10), y + sz(10), col.faint)
        return
    end
    D.text(self, D.fit(card.title or "", D.FONT_MEDIUM, w - sz(140)), x + sz(10), y + sz(8), col.text, D.FONT_MEDIUM)
    if card.cost then D.textRight(self, S.pointsText(card.cost), x + w - sz(10), y + sz(10), S.costColour(card.cost)) end
    local ty = y + sz(12) + D.height(D.FONT_MEDIUM)
    local lh = D.height(D.FONT_SMALL)
    local labelW = sz(90)
    for _, f in ipairs(card.lines or {}) do
        local lines = D.wrap(f[2] or "", D.FONT_SMALL, w - labelW - sz(20))
        if ty + lh > y + h - sz(4) then break end
        D.text(self, f[1], x + sz(10), ty, col.dim)
        for _, l in ipairs(lines) do
            if ty + lh > y + h - sz(4) then break end
            D.text(self, l, x + sz(10) + labelW, ty, f[3] or col.text)
            ty = ty + lh
        end
        ty = ty + sz(4)
    end
end

function Screen:render()
    local lx, ly, lw, lh = self:listArea()
    local hoverRow
    if self.hover then
        local _
        _, hoverRow = self:targetAt(self:getMouseX(), self:getMouseY())
    end
    self.liveSeen = {}
    self:setStencilRect(lx, ly, lw, lh)
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if y + r.h >= ly and y <= ly + lh then r.draw(self, lx, y, lw, r.h, r == hoverRow and self.hover or nil) end
        y = y + r.h
    end
    self:clearStencilRect()
    self:placeLive()

    local sx, sy, sw, sh, ty, th = self:scrollThumb()
    if sx then
        D.rect(self, sx, ty, sw, th, col.row)
        D.rect(self, sx, sy, sw, sh, self.barDrag and col.accent or col.dim)
    end

    local _, panel = self:geometry()
    self:drawCard(panel.x + PAD, ly + lh + sz(8), panel.w - 2 * PAD, CARD - sz(4))

    self:drawSpots()
    self:drawLocks(self:getMouseX(), self:getMouseY())

    if self.trying then
        local stage = self:geometry()
        local text = T("UI_RVFCreator_trying", "Trying on: %1", self.trying.label or "")
        local w = math.max(D.width(D.FONT_MEDIUM, text), D.width(D.FONT_SMALL, T("UI_RVFCreator_keep", "Click to keep it"))) + sz(24)
        local bx, by = stage.x + sz(16), stage.y + stage.h - sz(96)
        D.rect(self, bx, by, w, sz(54), col.panel, 0.92)
        D.border(self, bx, by, w, sz(54), col.accent)
        D.text(self, text, bx + sz(12), by + sz(6), col.text, D.FONT_MEDIUM)
        D.text(self, T("UI_RVFCreator_keep", "Click to keep it"), bx + sz(12), by + sz(10) + D.height(D.FONT_MEDIUM), col.dim)
    end
end

function Screen:onMouseWheel(del)
    local stage = self:geometry()
    if D.inside(self:getMouseX(), self:getMouseY(), stage.x, stage.y, stage.w, stage.h) then
        self:zoomBy(-del)
        return true
    end
    self.scroll = (self.scroll or 0) + del * sz(48)
    self:clampScroll()
    return true
end

Screen.LOCKS = { "body", "face", "clothes" }

function Screen:randomise()
    self:endTry()
    local P = C.Presets
    local keep = {}
    local any = false
    for _, g in ipairs(Screen.LOCKS) do
        if self.locks and self.locks[g] then keep[g] = true; any = true end
    end
    local before = any and P.capture("-") or nil
    C.History.busy = true
    local ok, err = pcall(function()
        M.randomLook()
        if not keep.body then
            local ready = {}
            for _, b in ipairs(C.Body.builds()) do
                if b.ready and b.build ~= C.Body.GAME then table.insert(ready, b.build) end
            end
            if #ready > 0 then C.Body.set(ready[ZombRand(#ready) + 1]) end
        end
        if not keep.face and C.Looks.available() then
            local faces = {}
            for _, o in ipairs(C.Looks.faces()) do
                if not o.photo or self.facePhoto then table.insert(faces, o) end
            end
            if #faces > 0 then C.Looks.setFace(faces[ZombRand(#faces) + 1].name) end
        end
        if not keep.face and C.Face.usingFace() then C.Face.randomise() end
        if before then P.apply(before, keep) end
    end)
    C.History.busy = false
    if not ok then C.log("randomise failed: " .. tostring(err)) end
    C.Body.apply()
    self:syncNames()
    self:changed()
end

function Screen:lockRects()
    if not self.lockMenu then return {} end
    local b = self:barButtons()
    local labels = { body = T("UI_RVFCreator_keepBody", "Keep body and name"), face = T("UI_RVFCreator_keepFace", "Keep face and hair"),
        clothes = T("UI_RVFCreator_keepClothes", "Keep clothes") }
    local out = {}
    local y = BAR + sz(6)
    local w = 0
    for _, g in ipairs(Screen.LOCKS) do w = math.max(w, D.width(D.FONT_SMALL, labels[g]) + sz(20)) end
    for _, g in ipairs(Screen.LOCKS) do
        table.insert(out, { x = b.random.x + b.random.w - w, y = y, w = w, h = D.height(D.FONT_SMALL) + sz(10), id = g, label = labels[g] })
        y = y + D.height(D.FONT_SMALL) + sz(14)
    end
    return out
end

function Screen:drawLocks(mx, my)
    local rects = self:lockRects()
    if #rects == 0 then return end
    local first, last = rects[1], rects[#rects]
    D.rect(self, first.x - sz(8), first.y - sz(6), first.w + sz(16), last.y + last.h - first.y + sz(12), col.panel, 0.96)
    D.border(self, first.x - sz(8), first.y - sz(6), first.w + sz(16), last.y + last.h - first.y + sz(12), col.accent)
    for _, r in ipairs(rects) do
        D.chip(self, r.x, r.y, r.label, self.locks and self.locks[r.id], D.inside(mx, my, r.x, r.y, r.w, r.h))
    end
end

function Screen:onMouseDown(x, y)
    local b = self:barButtons()
    if D.inside(x, y, b.play.x, b.play.y, b.play.w, b.play.h) then self:play() return true end
    for _, r in ipairs(self:lockRects()) do
        if D.inside(x, y, r.x, r.y, r.w, r.h) then
            self.locks = self.locks or {}
            self.locks[r.id] = not self.locks[r.id] or nil
            return true
        end
    end
    if D.inside(x, y, b.random.x + b.random.w - sz(26), b.random.y, sz(26), b.random.h) then self.lockMenu = not self.lockMenu return true end
    self.lockMenu = nil
    if D.inside(x, y, b.random.x, b.random.y, b.random.w, b.random.h) then self:randomise() return true end
    if D.inside(x, y, b.saved.x, b.saved.y, b.saved.w, b.saved.h) then self:toggleDrawer() return true end
    if D.inside(x, y, b.back.x, b.back.y, b.back.w, b.back.h) then self:back() return true end
    if D.inside(x, y, b.undo.x, b.undo.y, b.undo.w, b.undo.h) then self:history(-1) return true end
    if D.inside(x, y, b.redo.x, b.redo.y, b.redo.w, b.redo.h) then self:history(1) return true end
    local rr = self:resetRect()
    if rr and D.inside(x, y, rr.x, rr.y, rr.w, rr.h) then self:resetStep() return true end
    for _, r in ipairs(self:railRects()) do
        if D.inside(x, y, r.x, r.y, r.w, r.h) then self:selectStep(r.step) return true end
    end
    for _, r in ipairs(self:tabRects()) do
        if D.inside(x, y, r.x, r.y, r.w, r.h) then self:selectTab(r.tab) return true end
    end
    for _, r in ipairs(self:poseRects()) do
        if D.inside(x, y, r.x, r.y, r.w, r.h) then self:setPose(r.id) return true end
    end
    for _, c in ipairs(self:cameraRects()) do
        if D.inside(x, y, c.x, c.y, c.w, c.h) then
            if c.id == "left" then self.avatar:setDirection(self.avatar:getDirection():RotLeft())
            elseif c.id == "right" then self.avatar:setDirection(self.avatar:getDirection():RotRight())
            else self:setCamera(c.id) end
            return true
        end
    end
    local sx, _, sw, _, ty, th = self:scrollThumb()
    if sx and D.inside(x, y, sx - 2, ty, sw + 4, th) then
        self.barDrag = { y = y, scroll = self.scroll }
        return true
    end
    local target = self:targetAt(x, y)
    if target and target.click then
        if self.trying and self.trying.key == target.key then self.trying = nil end
        getSoundManager():playUISound("UIActivateButton")
        local ok, err = pcall(target.click)
        if not ok then C.log("click failed: " .. tostring(err)) end
    end
    return true
end

function Screen:onRightMouseDown(x, y)
    local target = self:targetAt(x, y)
    if target and target.rightClick then
        local ok, err = pcall(target.rightClick)
        if not ok then C.log("right click failed: " .. tostring(err)) end
    end
    return true
end

function Screen:dragTo(y)
    local _, _, _, sh, _, th = self:scrollThumb()
    if not sh or not self.barDrag then return end
    local span = th - sh
    if span <= 0 then return end
    self.scroll = self.barDrag.scroll + (y - self.barDrag.y) * self:maxScroll() / span
    self:clampScroll()
end

function Screen:onMouseMove()
    if self.barDrag then self:dragTo(self:getMouseY()) end
end

function Screen:onMouseMoveOutside()
    if self.barDrag then self:dragTo(self:getMouseY()) end
end

function Screen:onMouseUp()
    self.barDrag = nil
end

function Screen:onMouseUpOutside()
    self.barDrag = nil
end

function Screen:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:back() return end
    if not (isCtrlKeyDown and isCtrlKeyDown()) then return end
    local shift = isShiftKeyDown and isShiftKeyDown()
    if key == Keyboard.KEY_Z then self:history(shift and 1 or -1) elseif key == Keyboard.KEY_Y then self:history(1) end
end

function Screen.takeKeys(host)
    if host.rvfKeys then return end
    host.rvfKeys = true
    local original = host.onKeyRelease
    host.onKeyRelease = function(self, key, ...)
        local s = Screen.instance
        if s and s.parent == self and s:isVisible() then
            self.rvfTookKey = key
            return s:onKeyRelease(key)
        end
        if original then return original(self, key, ...) end
    end
    if host ~= MainScreen.instance then
        local consumed = host.isKeyConsumed
        host.isKeyConsumed = function(self, key, ...)
            if self.rvfTookKey == key then
                self.rvfTookKey = nil
                return true
            end
            local s = Screen.instance
            if s and s.parent == self and key == Keyboard.KEY_ESCAPE then return true end
            return consumed and consumed(self, key, ...) or false
        end
        host:setWantKeyEvents(true)
    end
end

function Screen:close()
    self:setVisible(false)
    if self.parent then self.parent:removeChild(self) end
    if Screen.instance == self then
        Screen.instance = nil
        C.logWindow("full creator", false)
    end
end

function Screen:back()
    self:endTry()
    C.Body.clear()
    C.Face.clear()
    C.Height.clear(self.avatar)
    self:close()
    M.back()
end

function Screen:play()
    self:endTry()
    if not M.canPlay() then
        self:flash(T("UI_RVFCreator_overBudgetTip", "You've spent more points than you have. Drop a good trait or take a bad one."))
        return
    end
    self:readNames()
    C.Start.commit()
    C.Body.clear()
    C.Face.clear()
    C.Height.clear(self.avatar)
    self:close()
    M.play()
end

return Screen
