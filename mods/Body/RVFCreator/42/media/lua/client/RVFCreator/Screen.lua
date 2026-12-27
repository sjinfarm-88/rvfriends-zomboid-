require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "ISUI/ISUI3DModel"
require "RVFCreator/Core"
require "RVFCreator/Model"
require "RVFCreator/Draw"
require "RVFCreator/Pane"
require "RVFCreator/Sections"
require "RVFCreator/Look"
require "RVFCreator/Wear"
require "RVFCreator/Job"
require "RVFCreator/Start"
require "RVFCreator/Body"
require "RVFCreator/Tones"
require "RVFCreator/Height"
require "RVFCreator/History"
require "RVFCreator/Live"

local C = RVFCreator
local M = C.Model
local D = C.Draw
local S = C.Sections
local Look, Wear, Job = C.Look, C.Wear, C.Job
local col = C.color
local T = C.text

local Screen = ISPanel:derive("RVFCreatorScreen")
C.Screen = Screen
C.Live.addTo(Screen)

local sz = D.px
local TRY_DELAY = 120
local MESSAGE_MS, SETTLE_MS = 5000, 600
local LEAST_TRAIT_ROWS = 3

Screen.CAMERA = {
    full = { zoom = 0, y = 0 },
    torso = { zoom = 10, y = -0.66 },
    face = { zoom = 17.5, y = -0.88 },
    legs = { zoom = 9, y = -0.28 },
    feet = { zoom = 17, y = -0.11 },
}
Screen.CAMERAS = { { "full", "UI_RVFCreator_camFull", "Full body" }, { "face", "UI_RVFCreator_camFace", "Face" }, { "torso", "UI_RVFCreator_camTorso", "Torso" },
    { "legs", "UI_RVFCreator_camLegs", "Legs" }, { "feet", "UI_RVFCreator_camFeet", "Feet" } }

Screen.POSES = {
    { id = "idle", label = "Stand" }, { id = "walk", label = "Walk", event = "EventWalk" }, { id = "run", label = "Run", event = "EventRun" },
    { id = "sneak", label = "Sneak", ext = 42201 }, { id = "crouch", label = "Crouch", ext = 42202 }, { id = "aim", label = "Aim", ext = 42203 },
    { id = "wave", label = "Wave", ext = 42211, once = true }, { id = "salute", label = "Salute", ext = 42212, once = true },
    { id = "shrug", label = "Shrug", ext = 42213, once = true }, { id = "thumbsup", label = "Thumbs up", ext = 42214, once = true },
    { id = "clap", label = "Clap", ext = 42215, once = true },
}
-- Small movements while standing; numbers of our own, because other mods add moves under the game's
Screen.FIDGETS = { 42221, 42222, 42223 }

Screen.VIEWS = { { "job", "UI_RVFCreator_viewJob", "Job and traits" }, { "look", "UI_RVFCreator_viewLook", "Look and clothes" } }
Screen.PARTS = { job = { "job", "traits" }, look = { "people", "body", "face", "clothes", "kit" } }
Screen.LOCKS = { { "body", "UI_RVFCreator_keepBody", "Keep body and name" }, { "face", "UI_RVFCreator_keepFace", "Keep face and hair" },
    { "clothes", "UI_RVFCreator_keepClothes", "Keep clothes" } }

function Screen.topInset(width)
    local mods = getActivatedMods()
    if not mods:contains("ZombieBuddy") and not mods:contains("\\ZombieBuddy") then return 0 end
    local line = getTextManager():getFontHeight(UIFont.Small)
    local lines = 1 + math.ceil(64 * 26 * line * 0.38 / math.max(width, 800))
    return math.min(line * lines + 8, 140)
end

function Screen.open()
    local ms = MainScreen.instance
    D.setSize("small")
    M.prepare()
    C.Start.reset()
    C.Body.reset()
    C.Face.reset()
    C.Tones.reset()
    C.Height.reset()
    C.Tones.fit()
    C.Face.clearSpongieFace()
    C.Body.apply()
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
    o:setView("look")
    C.logWindow("full creator", true)
end

function Screen:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.turnAccum = 0
    o.zoom = 0
    o.camera = "full"
    o.tab = "look"
    o.zones = {}
    o.panes = {}
    for _, id in ipairs({ "people", "left", "wear", "grid", "card", "pockets", "jobs", "jobcard", "traits", "given", "skills", "traitcard" }) do
        o.panes[id] = C.Pane.new(o, id)
    end
    o:setAnchorRight(true)
    o:setAnchorBottom(true)
    return o
end

local function entry(screen, font, onChange)
    local box = ISTextEntryBox:new("", 0, 0, 10, sz(26))
    box.font = font
    box.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    box.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    box:initialise()
    box:instantiate()
    box.onTextChange = onChange
    screen:addChild(box)
    return box
end

function Screen:createChildren()
    local screen = self
    local avatar = ISUI3DModel:new(0, 0, 10, 10)
    self.avatar = avatar
    self:addChild(avatar)
    avatar:setDirection(IsoDirections.S)
    avatar:setIsometric(false)
    avatar:setDoRandomExtAnimations(false)
    avatar:setSurvivorDesc(MainScreen.instance.desc)
    avatar.onMouseDown = function(_, x)
        local mx, my = screen:getMouseX(), screen:getMouseY()
        if screen:zoneAt(mx, my) then return screen:onMouseDown(mx, my) end
        screen.lockMenu, screen.poseMenu = nil, nil
        screen.turning = x
        return true
    end
    avatar.onMouseMove = function(_, dx) screen:turn(dx) end
    avatar.onMouseMoveOutside = function(_, dx) screen:turn(dx) end
    avatar.onMouseUp = function() screen.turning = nil; return true end
    avatar.onMouseUpOutside = function() screen.turning = nil end
    avatar.onMouseWheel = function(_, del) screen:zoomBy(-del); return true end
    for _, pane in pairs(self.panes) do pane.avatar = avatar end

    self.firstBox = entry(self, D.FONT_MEDIUM, function() screen:readNames() end)
    self.lastBox = entry(self, D.FONT_MEDIUM, function() screen:readNames() end)
    self.boxes = {}
    for id, hint in pairs({ grid = { "UI_RVFCreator_searchClothes", "Search all clothes" }, jobs = { "UI_RVFCreator_searchJobs", "Search jobs" },
        traits = { "UI_RVFCreator_searchTraits", "Search traits" }, left = { "UI_RVFCreator_searchStyles", "Search styles" } }) do
        local pane = self.panes[id]
        local box = entry(self, D.FONT_SMALL, function(b)
            pane.search = b:getInternalText() or ""
            pane.scroll = 0
            screen:rebuild()
        end)
        box:setClearButton(true)
        box:setPlaceholderText(T(hint[1], hint[2]))
        self.boxes[id] = box
    end
    self:syncNames()
end

function Screen:clearSearch(id)
    self.panes[id].search = ""
    if self.boxes[id] then self.boxes[id]:setText("") end
end

function Screen:syncNames()
    if not self.firstBox then return end
    local first, last = M.name()
    self.syncing = true
    self.firstBox:setText(first or "")
    self.lastBox:setText(last or "")
    self.syncing = nil
end

function Screen:liveSurvivor()
    return MainScreen.instance.desc
end

function Screen:bareHead()
    return M.without(Wear.coversHead)
end

function Screen:fitHead()
    C.Body.apply()
end

function Screen:listArea()
    local clip = self.clip
    if clip then return clip.x, clip.y, clip.w, clip.h end
    return 0, 0, self.width, self.height
end

function Screen:fullName()
    local first, last = M.name()
    return (((first or "") .. " " .. (last or "")):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Screen:readNames()
    if self.syncing then return end
    M.setName(self.firstBox:getInternalText(), self.lastBox:getInternalText())
    C.History.recordName()
end

function Screen:frame()
    local v = self.height / 1440
    local u = math.min(self.width / 2560, v * 1.1)
    local function X(n) return math.floor(n * u + 0.5) end
    local function Y(n) return math.floor(n * v + 0.5) end
    local f = { X = X, Y = Y, pad = X(24) }
    f.bottom = { x = X(48), y = self.height - Y(128), w = self.width - 2 * X(48) }
    f.left = { x = X(48), y = Y(120), w = X(640), h = self.height - Y(280) }
    f.right = { x = self.width - X(48) - X(880), y = Y(120), w = X(880), h = self.height - Y(280) }
    local mid = f.left.x + f.left.w
    f.stage = { x = mid + X(16), y = Y(110), w = f.right.x - mid - X(32), h = self.height - Y(110) - Y(216) }
    f.centre = f.stage.x + f.stage.w / 2
    return f
end

local function placeBox(box, x, y, w, h, shown)
    local line = D.height(box.font) + 6
    box.frame = shown and { x = x, y = y, w = w, h = h } or nil
    box:setX(x + sz(8))
    box:setY(y + math.floor((h - line) / 2))
    box:setWidth(w - sz(12))
    box:setHeight(line)
    box:setVisible(shown == true)
end

function Screen:drawBoxes()
    local all = { self.firstBox, self.lastBox }
    for _, box in pairs(self.boxes) do table.insert(all, box) end
    for _, box in ipairs(all) do
        local f = box.frame
        if f then
            D.rect(self, f.x, f.y, f.w, f.h, { r = 0, g = 0, b = 0 }, 0.45)
            D.border(self, f.x, f.y, f.w, f.h, box:isFocused() and col.accent or col.line)
        end
    end
end

function Screen:layout()
    local f = self:frame()
    self.f = f
    local X, Y = f.X, f.Y
    local look = self.view == "look"
    local p = self.panes
    self.avatar:setX(f.stage.x)
    self.avatar:setY(f.stage.y)
    self.avatar:setWidth(f.stage.w)
    self.avatar:setHeight(f.stage.h)
    for _, pane in pairs(p) do pane:place(0, 0, 0, 0) end

    local small, medium = D.height(D.FONT_SMALL), D.height(D.FONT_MEDIUM)
    local boxH = math.max(Y(44), medium + sz(10))
    local searchH = small + sz(16)
    local l, r = f.left, f.right
    local x, w = l.x + f.pad, l.w - 2 * f.pad
    local rows = {}
    f.rows = rows

    rows.names = l.y + Y(18)
    rows.boxes = rows.names + small + sz(4)
    local nameW = math.floor((w - 2 * X(14)) * 0.325)
    f.voice = { x = x + 2 * (nameW + X(14)), y = rows.boxes, w = w - 2 * (nameW + X(14)), h = boxH }
    placeBox(self.firstBox, x, rows.boxes, nameW, boxH, look and not self.saved)
    placeBox(self.lastBox, x + nameW + X(14), rows.boxes, nameW, boxH, look and not self.saved)
    rows.people = rows.boxes + boxH + Y(20)
    rows.tiles = rows.people + math.max(medium, small + sz(12)) + sz(8)
    rows.tabs = rows.tiles + sz(136) + Y(14)
    rows.tabsH = medium + sz(16)
    local top = rows.tabs + rows.tabsH + Y(14)
    local bottom = l.y + l.h - Y(16)
    local searching = look and not self.saved and self.tab == "look" and self.lookPage and self.lookPage.search == true
    placeBox(self.boxes.left, x, top, w, searchH, searching == true)
    if searching then top = top + searchH + sz(8) end
    if self.saved then
        p.left:place(x, l.y + Y(20) + D.height(D.FONT_LARGE) + sz(10), w + sz(14), bottom - l.y - Y(20) - D.height(D.FONT_LARGE) - sz(10))
    elseif look then
        p.people:place(x, rows.tiles, w + sz(14), sz(146))
        p.left:place(x, top, w + sz(14), bottom - top)
    end

    local jobBox = math.min(X(260), w * 0.45)
    placeBox(self.boxes.jobs, x + w - jobBox, l.y + Y(18), jobBox, searchH, not look and not self.saved)
    rows.jobCard = l.y + l.h - Y(16) - math.max(Y(300), sz(250))
    if not look and not self.saved then
        local jy = l.y + Y(18) + searchH + sz(10)
        p.jobs:place(x, jy, w + sz(14), rows.jobCard - jy - Y(14))
        p.jobcard:place(x + X(16), rows.jobCard + Y(16), w - X(20), l.y + l.h - Y(32) - rows.jobCard)
    end

    local rx, rw = r.x + f.pad, r.w - 2 * f.pad
    f.rx, f.rw = rx, rw
    rows.head = r.y + Y(20)
    rows.body = rows.head + math.max(medium, searchH) + Y(18)
    local chartW = math.floor(rw * 0.55)
    local gx = rx + chartW + X(24)
    local gw = rx + rw - gx
    f.grid = { x = gx, w = gw }
    rows.pockets = r.y + r.h - Y(16) - sz(84)
    rows.pocketHead = rows.pockets - medium - sz(8)
    rows.card = rows.pocketHead - Y(18) - math.max(Y(236), sz(200))
    placeBox(self.boxes.grid, gx, rows.body, gw, searchH, look and self.gridPage ~= "outfits")
    if look then
        p.wear:place(rx, rows.body, chartW + sz(14), rows.card - rows.body - Y(18))
        local gy = self.gridPage == "outfits" and rows.body or rows.body + searchH + sz(8)
        p.grid:place(gx, gy, gw + sz(14), rows.card - gy - Y(18))
        p.card:place(rx + X(20), rows.card + Y(14), rw - X(30), rows.pocketHead - Y(18) - rows.card - Y(24))
        p.pockets:place(rx, rows.pockets, rw + sz(14), sz(84))
    end

    local traitBox = math.min(X(330), rw * 0.4)
    placeBox(self.boxes.traits, rx + math.floor(rw * 0.16), rows.head - sz(4), traitBox, searchH, not look)
    rows.kinds = rows.body
    f.givenH = sz(49) * (look and 1 or Job.givenRows(p.given, rw + sz(14)))
    local cardH, skillsH = math.max(Y(150), sz(132)), math.max(Y(215), sz(170))
    local listH = r.y + r.h - Y(16) - cardH - skillsH - medium - f.givenH - 2 * small - 3 * Y(18) - sz(24) - rows.kinds
    local short = math.max(0, LEAST_TRAIT_ROWS * sz(49) - listH)
    local offSkills = math.min(short, skillsH - sz(54))
    skillsH = skillsH - offSkills
    cardH = cardH - math.min(short - offSkills, cardH - sz(84))
    rows.traitCard = r.y + r.h - Y(16) - cardH
    rows.skills = rows.traitCard - Y(18) - skillsH
    rows.skillHead = rows.skills - medium - sz(8)
    rows.given = rows.skillHead - Y(18) - f.givenH
    rows.givenHead = rows.given - small - sz(8)
    if not look then
        p.traits:place(rx, rows.kinds + small + sz(8), rw + sz(14), rows.givenHead - Y(18) - rows.kinds - small - sz(8))
        p.given:place(rx, rows.given, rw + sz(14), f.givenH)
        p.skills:place(rx, rows.skills, rw + sz(14), rows.traitCard - Y(18) - rows.skills)
        p.traitcard:place(rx + X(20), rows.traitCard + Y(12), rw - X(30), r.y + r.h - Y(28) - rows.traitCard)
    end
    for _, pane in pairs(p) do pane:measure() end
end

function Screen:onResize()
    ISPanel.onResize(self)
    self:layout()
    self:rebuild()
end

function Screen:setCamera(name)
    local cam = Screen.CAMERA[name] or Screen.CAMERA.full
    self.camera = name
    self.zoom = cam.zoom
    self.avatar:setZoom(cam.zoom)
    self.avatar:setYOffset(cam.y)
end

function Screen:zoomBy(step)
    local cam = Screen.CAMERA[self.camera]
    if cam then self.zoomFrom = cam.zoom > 0 and cam or Screen.CAMERA.face end
    self.zoom = math.max(0, math.min(20, self.zoom + step))
    self.camera = nil
    local near = self.zoomFrom or Screen.CAMERA.face
    self.avatar:setZoom(self.zoom)
    self.avatar:setYOffset(-0.5 + (near.y + 0.5) * math.min(1, self.zoom / near.zoom))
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

function Screen:fidget(now)
    self.nextFidget = self.nextFidget or now + 6000 + ZombRand(8000)
    if now < self.nextFidget then return end
    self.nextFidget = nil
    local standing = (self.pose or "idle") == "idle" and #(self.poseSteps or {}) == 0
    if standing and self.camera == "full" and not self.trying then
        self.poseSteps = { { ext = Screen.FIDGETS[ZombRand(#Screen.FIDGETS) + 1] } }
    end
end

function Screen:pickPose(id)
    self.poseMenu = nil
    self:setPose(id)
end

function Screen:setView(view)
    self:endTry()
    self:hideLive()
    self.view = view
    self.saved = nil
    self:setCamera("full")
    self:setBuilders()
    self:layout()
    self:rebuild()
end

function Screen:openTab(tab)
    self.tab = tab
    self:openLook(nil)
end

function Screen:openLook(id)
    self:endTry()
    local p = self.panes.left
    if self.lookPage == nil and id then self.homeScroll = p.scroll end
    self:clearSearch("left")
    self.lookPage = nil
    local camera = "full"
    if self.tab == "look" and id then
        local page, build = Look.page(id)
        self.lookPage = page
        self.lookBuild = build
        camera = page.camera or "face"
    end
    self:setCamera(camera)
    self:setBuilders()
    self:layout()
    p.scroll = not id and self.tab == "look" and self.homeScroll or 0
    self:rebuild()
end

function Screen:openGrid(page)
    self:endTry()
    self:clearSearch("grid")
    self.gridPage = page
    self.panes.grid.scroll = 0
    self:setBuilders()
    self:layout()
    self:rebuild()
end

local function gridBack(title, build)
    return function(pane)
        local rows = { C.Widgets.back(title, { key = "grid:back", click = function() pane.screen:openGrid(nil) end }) }
        return S.append(rows, build(pane))
    end
end

function Screen:setBuilders()
    local p = self.panes
    local look = self.view == "look"
    for _, pane in pairs(p) do pane.build = nil end
    if self.saved then
        p.left.build = S.saved
    elseif look then
        p.people.build = Look.people
        p.left.build = self.lookPage and self.lookBuild or Look.BUILD[self.tab]
    else
        p.jobs.build, p.jobcard.build = Job.list, Job.card
    end
    if look then
        p.wear.build, p.card.build, p.pockets.build = Wear.chart, Wear.card, Wear.pockets
        p.grid.build = self.gridPage == "outfits" and gridBack(T("UI_RVFCreator_outfits", "Outfits"), S.outfits)
            or self.gridPage == "pockets" and gridBack(T("UI_RVFCreator_pockets", "Pockets"), S.pockets) or Wear.grid
    else
        p.traits.build, p.given.build, p.skills.build, p.traitcard.build = Job.traits, Job.given, Job.skills, Job.traitCard
    end
end

function Screen:showSaved(on)
    self:endTry()
    self:hideLive()
    self.saved = on or nil
    self.panes.left.pendingDelete = nil
    self.panes.left.scroll = 0
    self:setBuilders()
    self:layout()
    self:rebuild()
end

function Screen:rebuild()
    if not self.trying then C.History.record() end
    self.pointsLeft = M.points()
    if self.view == "look" then
        Wear.read(self)
        Wear.slotOf(self)
    end
    if self.view == "job" and self.f.givenH ~= sz(49) * Job.givenRows(self.panes.given, self.panes.given.w) then self:layout() end
    self.counts = { traits = #M.selectedTraits(), worn = 0 }
    for _, g in pairs(self.wear or {}) do self.counts.worn = self.counts.worn + #g.worn end
    for _, pane in pairs(self.panes) do pane:fill() end
    self.hover = nil
end

function Screen:refresh()
    self:fitHead()
    self.avatar:setSurvivorDesc(MainScreen.instance.desc)
end

function Screen:changed()
    self.trying = nil
    self:staleLive()
    C.Tones.fit()
    if (C.Face.get("age") or 0) > S.ageMax() then C.Face.setDetail("age", S.ageMax()) end
    C.Body.apply()
    C.Face.apply()
    C.Height.preview(self.avatar)
    self:refresh()
    if self.lookPage and self.lookPage.when and not self.lookPage.when() then self:openLook(nil) else self:rebuild() end
end

function Screen:flash(text, good)
    self.message = { text = text, good = good, until_ = getTimestampMs() + MESSAGE_MS }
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

function Screen:zoneAt(mx, my)
    for i = #self.zones, 1, -1 do
        local z = self.zones[i]
        if D.inside(mx, my, z.x, z.y, z.w, z.h) then return z end
    end
end

function Screen:paneAt(mx, my)
    for _, pane in pairs(self.panes) do
        if pane.h > 0 and pane:has(mx, my) then return pane end
    end
end

function Screen:targetAt(mx, my)
    local pane = self:paneAt(mx, my)
    return pane and pane:targetAt(mx, my), pane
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
        self.trying = { key = target.key, revert = revert }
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

function Screen:bodyLoading()
    return C.Body.pending ~= nil
end

-- A body's versions without head or ears can load a moment after the body itself, so it is dressed once more
function Screen:awaitBody(now)
    local arrived = C.Body.retry()
    if not arrived and not (self.settleAt and now >= self.settleAt) then return end
    self.settleAt = arrived and now + SETTLE_MS or nil
    self:staleLive()
    self:refresh()
end

function Screen:update()
    if ISPanel.update then ISPanel.update(self) end
    self:awaitBody(getTimestampMs())
    self:stepPose()
    self:fidget(getTimestampMs())
    local mx, my = self:getMouseX(), self:getMouseY()
    local zone = self:zoneAt(mx, my)
    self.hotZone = zone and zone.key or nil
    local target = not zone and self:targetAt(mx, my) or nil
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

function Screen:resetView()
    self:endTry()
    C.History.resetTo(Screen.PARTS[self.view])
    self:syncNames()
    self:changed()
    self:flash(T("UI_RVFCreator_resetDone2", "This page is back to how it was when you opened the creator. Undo brings your changes back."), true)
end

function Screen:setFemale(female)
    self:endTry()
    M.setFemale(female)
    C.Body.apply()
    self:setPose("idle")
    self:syncNames()
    self:changed()
end

function Screen:randomName()
    SurvivorFactory.randomName(MainScreen.instance.desc)
    M.setName(MainScreen.instance.desc:getForename(), MainScreen.instance.desc:getSurname())
    self:syncNames()
    self:changed()
end

function Screen:tap(x, y, w, h, key, method, arg)
    table.insert(self.zones, { x = x, y = y, w = w, h = h, key = key, method = method, arg = arg })
    return self.hotZone == key
end

function Screen:segment(x, y, w, h, label, on, key, method, arg, font)
    font = font or D.FONT_SMALL
    local hot = self:tap(x, y, w, h, key, method, arg)
    D.rect(self, x, y, w, h, col.white, on and 0.10 or hot and 0.07 or 0.035)
    if on then D.rect(self, x, y + h - 3, w, 3, col.accent) end
    D.textCentre(self, D.fit(label, font, w - 6), x + w / 2, y + (h - D.height(font)) / 2, (on or hot) and col.text or col.dim, font)
end

function Screen:push(x, y, w, h, label, key, method, arg, look)
    look = look or {}
    local font = look.font or D.FONT_MEDIUM
    if look.off then
        D.round(self, x, y, w, h, 6, col.row, 0.5)
        D.textCentre(self, label, x + w / 2, y + (h - D.height(font)) / 2, col.faint, font)
        return
    end
    local hot = self:tap(x, y, w, h, key, method, arg)
    local fill = look.main and (hot and { r = 1, g = 0.78, b = 0.42 } or col.accent) or (hot or look.on) and col.rowHover or col.row
    D.round(self, x, y, w, h, 6, fill, look.main and 1 or 0.95)
    if look.on then D.rect(self, x + 6, y + h - 3, w - 12, 3, col.accent) end
    D.textCentre(self, D.fit(label, font, w - 8), x + w / 2, y + (h - D.height(font)) / 2, look.main and col.ink or col.text, font)
end

function Screen:drawTop(f)
    local X, Y = f.X, f.Y
    D.text(self, T("UI_RVFCreator_title", "New survivor"), X(48), Y(36), col.text, D.FONT_LARGE)
    local w = math.max(X(236), D.width(D.FONT_MEDIUM, "Look and clothes") + sz(20))
    local job, people = M.profession(), M.heritage()
    local under = {
        job = T("UI_RVFCreator_jobSummary", "%1, %2 traits", job and job:getUIName() or "", self.counts.traits),
        look = T("UI_RVFCreator_lookSummary", "%1, %2 pieces worn", people and people.name or T("UI_RVFCreator_human", "Human"), self.counts.worn),
    }
    local h = D.height(D.FONT_MEDIUM) + D.height(D.FONT_SMALL) + sz(18)
    for i, v in ipairs(Screen.VIEWS) do
        local x = f.centre - w - X(8) + (i - 1) * (w + X(16))
        local on = self.view == v[1]
        local hot = self:tap(x, Y(26), w, h, "view:" .. v[1], "setView", v[1])
        D.textCentre(self, T(v[2], v[3]), x + w / 2, Y(26) + sz(4), (on or hot) and col.text or col.dim, D.FONT_MEDIUM)
        D.textCentre(self, D.fit(under[v[1]], D.FONT_SMALL, w), x + w / 2, Y(26) + sz(6) + D.height(D.FONT_MEDIUM), on and col.dim or col.faint)
        if on then D.rect(self, x, Y(26) + h, w, 3, col.accent) end
    end
    local bw, bh = math.max(X(94), sz(70)), math.max(Y(44), sz(32))
    local x = self.width - X(48) - 3 * bw - 2 * X(8)
    self:push(x, Y(36), bw, bh, T("UI_RVFCreator_undo", "Undo"), "undo", "history", -1, { font = D.FONT_SMALL, off = not C.History.canUndo() })
    self:push(x + bw + X(8), Y(36), bw, bh, T("UI_RVFCreator_redo", "Redo"), "redo", "history", 1, { font = D.FONT_SMALL, off = not C.History.canRedo() })
    self:push(x + 2 * (bw + X(8)), Y(36), bw, bh, T("UI_RVFCreator_reset", "Reset"), "reset", "resetView", nil, { font = D.FONT_SMALL })
end

function Screen:drawLookHead(f)
    local X, rows = f.X, f.rows
    local x, w = f.left.x + f.pad, f.left.w - 2 * f.pad
    local small = D.height(D.FONT_SMALL)
    D.text(self, T("UI_RVFCreator_firstName", "First name"), x, rows.names, col.dim)
    local lx = self.lastBox.frame.x
    D.text(self, T("UI_RVFCreator_lastName", "Last name"), lx, rows.names, col.dim)
    local dice = T("UI_RVFCreator_randomShort", "Random")
    local dw = D.width(D.FONT_SMALL, dice)
    local dx = lx + self.lastBox.frame.w - dw
    if dx > lx + D.width(D.FONT_SMALL, "Last name") + sz(8) then
        local hot = self:tap(dx - 4, rows.names - 2, dw + 8, small + 4, "name:random", "randomName")
        D.text(self, dice, dx, rows.names, hot and col.text or col.accent)
    end
    local v = f.voice
    D.text(self, T("UI_characreation_voice", "Voice"), v.x, rows.names, col.dim)
    local hot = self:tap(v.x, v.y, v.w, v.h, "voice", "openVoice")
    D.rect(self, v.x, v.y, v.w, v.h, { r = 0, g = 0, b = 0 }, 0.45)
    D.border(self, v.x, v.y, v.w, v.h, hot and col.text or col.line)
    D.text(self, D.fit(self:voiceName(), D.FONT_MEDIUM, v.w - sz(48)), v.x + sz(10), v.y + (v.h - D.height(D.FONT_MEDIUM)) / 2, col.text, D.FONT_MEDIUM)
    local s = sz(26)
    local loud = self:tap(v.x + v.w - s - sz(12), v.y, s + sz(12), v.h, "voice:play", "playVoice")
    local icon = getTexture("media/ui/voiceon.png")
    if icon then D.texture(self, icon, v.x + v.w - s - sz(8), v.y + (v.h - s) / 2, s, s, loud and 1 or 0.75)
    else D.textCentre(self, ">", v.x + v.w - sz(18), v.y + (v.h - D.height(D.FONT_MEDIUM)) / 2, loud and col.text or col.dim, D.FONT_MEDIUM) end

    D.text(self, T("UI_RVFCreator_people", "People"), x, rows.people, col.text, D.FONT_MEDIUM)
    local sw, sh = math.max(X(96), sz(76)), small + sz(12)
    self:segment(x + w - 2 * sw - 2, rows.people, sw, sh, T("IGUI_char_Female", "Female"), M.isFemale(), "sex:f", "setFemale", true)
    self:segment(x + w - sw, rows.people, sw, sh, T("IGUI_char_Male", "Male"), not M.isFemale(), "sex:m", "setFemale", false)
    local tw = math.floor((w - 6) / #Look.TABS)
    for i, t in ipairs(Look.TABS) do
        self:segment(x + (i - 1) * (tw + 2), rows.tabs, tw, rows.tabsH, T(t.key, t.label), self.tab == t.id, "tab:" .. t.id, "openTab", t.id, D.FONT_MEDIUM)
    end
end

function Screen:voiceName()
    local now = M.voice()
    for _, v in ipairs(M.voices()) do
        if v.index == now then return v.label end
    end
    return ""
end

function Screen:openVoice()
    self.tab = "look"
    self:openLook("voice")
end

function Screen:playVoice()
    M.playVoice()
end

local function band(ui, x, y, w, h, c)
    D.rect(ui, x, y, w, h, col.white, 0.035)
    D.rect(ui, x, y, 3, h, c or col.accent)
end

function Screen:drawWearHead(f)
    local rows, x, w = f.rows, f.rx, f.rw
    D.text(self, T("UI_RVFCreator_clothes", "Clothes"), x, rows.head, col.text, D.FONT_MEDIUM)
    local bw, bh = math.max(f.X(330), sz(220)), D.height(D.FONT_SMALL) + sz(16)
    local bx, by = x + w - bw, rows.head - sz(4)
    local hot = self:tap(bx, by, bw, bh, "outfits", "openGrid", self.gridPage ~= "outfits" and "outfits" or nil)
    D.rect(self, bx, by, bw, bh, { r = 0, g = 0, b = 0 }, 0.45)
    D.border(self, bx, by, bw, bh, (hot or self.gridPage == "outfits") and col.accent or col.line)
    D.text(self, T("UI_RVFCreator_startOutfit", "Start from an outfit"), bx + sz(12), by + sz(8), col.text)
    D.art(self, "down", bx + bw - sz(28), by + (bh - sz(16)) / 2, sz(16), sz(16), hot and col.accent or col.dim)
    band(self, x, rows.card, w, rows.pocketHead - f.Y(18) - rows.card)
    D.text(self, T("UI_RVFCreator_pockets", "Pockets"), x, rows.pocketHead, col.text, D.FONT_MEDIUM)
    D.textRight(self, Wear.pocketText(), x + w, rows.pocketHead + sz(6), col.dim)
end

function Screen:drawJobHeads(f)
    local rows, x, w = f.rows, f.rx, f.rw
    local lx, lw = f.left.x + f.pad, f.left.w - 2 * f.pad
    if not self.saved then
        D.text(self, T("UI_RVFCreator_job", "Job"), lx, f.left.y + f.Y(22), col.text, D.FONT_MEDIUM)
        band(self, lx, rows.jobCard, lw, f.left.y + f.left.h - f.Y(16) - rows.jobCard)
    end
    D.text(self, T("UI_RVFCreator_traits", "Traits"), x, rows.head, col.text, D.FONT_MEDIUM)
    local left = self.pointsLeft
    D.textRight(self, T("UI_RVFCreator_pointsLeft", "%1 points left", left), x + w, rows.head, left >= 0 and col.accent or col.bad, D.FONT_MEDIUM)
    local half = math.floor((w - sz(18)) / 2)
    D.text(self, T("UI_RVFCreator_goodCost", "Good, cost points"), x, rows.kinds, col.good)
    D.text(self, T("UI_RVFCreator_badGive", "Bad, give points"), x + half + sz(18), rows.kinds, col.bad)
    D.rect(self, x, rows.givenHead - f.Y(9), w, 1, col.white, 0.12)
    D.text(self, T("UI_RVFCreator_givenTraits", "Comes with your job and people"), x, rows.givenHead, col.dim)
    D.rect(self, x, rows.skillHead - f.Y(9), w, 1, col.white, 0.12)
    D.text(self, T("UI_RVFCreator_skillsDayOne", "Skills on day one"), x, rows.skillHead, col.text, D.FONT_MEDIUM)
    band(self, x, rows.traitCard, w, f.right.y + f.right.h - f.Y(16) - rows.traitCard, col.dim)
end

function Screen:drawStage(f)
    local X, Y = f.X, f.Y
    local s = f.stage
    D.art(self, "glow", f.centre - X(750), Y(-60), X(1500), Y(1500), col.glow, 0.42)
    D.art(self, "floor", f.centre - X(380), s.y + s.h - Y(96), X(760), Y(120), { r = 0, g = 0, b = 0 }, 0.8)
end

function Screen:drawStageButtons(f)
    local s = f.stage
    local h = D.height(D.FONT_SMALL) + sz(18)
    local w = math.min(math.max(f.X(92), sz(64)), (s.w - sz(20)) / 7)
    local y = s.y + s.h + f.Y(12)
    local total = 5 * (w + 2) + sz(12) + 2 * w
    local x = f.centre - total / 2
    for _, c in ipairs(Screen.CAMERAS) do
        self:segment(x, y, w, h, T(c[2], c[3]), self.camera == c[1], "cam:" .. c[1], "setCamera", c[1])
        x = x + w + 2
    end
    x = x + sz(12)
    local now = T("UI_RVFCreator_pose_idle", "Stand")
    for _, p in ipairs(Screen.POSES) do
        if p.id == (self.pose or "idle") then now = T("UI_RVFCreator_pose_" .. p.id, p.label) end
    end
    self:segment(x, y, 2 * w, h, T("UI_RVFCreator_poseIs", "Pose: %1", now), self.poseMenu, "poses", "toggle", "poseMenu")
    f.poses = { x = x, y = y, w = 2 * w }
    local hintY = y + h + f.Y(8)
    if hintY + D.height(D.FONT_SMALL) <= f.bottom.y then
        D.textCentre(self, T("UI_RVFCreator_drag", "Drag to turn, scroll to zoom"), f.centre, hintY, col.faint)
    end
end

function Screen:toggle(field)
    self[field] = not self[field] or nil
end

function Screen:openSaved()
    self:showSaved(not self.saved)
end

function Screen:drawBottom(f)
    local X, Y = f.X, f.Y
    local b = f.bottom
    local h = math.max(Y(56), D.height(D.FONT_MEDIUM) + sz(14))
    local y = b.y + Y(28)
    D.rect(self, b.x, b.y, b.w, 1, col.white, 0.12)
    local x = b.x
    local function button(label, w, key, method, arg, look)
        w = math.max(X(w), D.width((look or {}).font or D.FONT_MEDIUM, label) + sz(28))
        self:push(x, y, w, h, label, key, method, arg, look)
        x = x + w
        return w
    end
    button(T("UI_RVFCreator_back", "Back"), 150, "back", "back")
    x = x + X(16)
    button(T("UI_RVFCreator_presets", "Saved characters"), 270, "saved", "openSaved", nil, { on = self.saved })
    x = x + X(16)
    button(T("UI_RVFCreator_random", "Randomise"), 210, "random", "randomise")
    x = x + 2
    f.keep = { x = x, y = y }
    f.keep.w = button(self:keepText(), 250, "keep", "toggle", "lockMenu", { font = D.FONT_SMALL, on = self.lockMenu })
    x = x + X(24)
    local left = self.pointsLeft
    local pw = math.max(X(220), sz(170))
    local px = b.x + b.w - pw
    if left >= 0 then
        self:push(px, y, pw, h, T("UI_RVFCreator_play", "Play"), "play", "play", nil, { main = true })
    else
        self:push(px, y, pw, h, T("UI_RVFCreator_overBy", "%1 points over", -left), "play", nil, nil, { off = true })
    end
    local tw = D.width(D.FONT_SMALL, T("UI_RVFCreator_points", "Points left")) + sz(14)
    local nw = D.width(D.FONT_LARGE, tostring(left))
    D.textRight(self, tostring(left), px - X(20), y + (h - D.height(D.FONT_LARGE)) / 2, left >= 0 and col.accent or col.bad, D.FONT_LARGE)
    D.textRight(self, T("UI_RVFCreator_points", "Points left"), px - X(20) - nw - sz(10), y + (h - D.height(D.FONT_SMALL)) / 2, col.dim)
    self:drawHint(x, y, px - X(20) - nw - tw - X(24) - x, h)
end

function Screen:drawHint(x, y, w, h)
    local text, c = T("UI_RVFCreator_hint", "Point at anything to try it on. Click to keep it."), col.dim
    if self.pointsLeft < 0 then text, c = T("UI_RVFCreator_overBudgetTip", "You've spent more points than you have. Drop a good trait or take a bad one."), col.bad end
    if self.trying then text, c = T("UI_RVFCreator_hintTrying", "Trying it on. Click to keep it."), col.accent end
    local m = self.message
    if m and getTimestampMs() < m.until_ then text, c = m.text, m.good and col.good or col.bad end
    local lines = D.wrap(text, D.FONT_SMALL, w)
    local most = math.min(#lines, math.max(1, math.floor((h + sz(20)) / D.height(D.FONT_SMALL))))
    if #lines > most then lines[most] = D.fit(lines[most] .. " " .. lines[most + 1], D.FONT_SMALL, w) end
    local ty = y + (h - most * D.height(D.FONT_SMALL)) / 2
    for i = 1, most do D.text(self, lines[i], x, ty + (i - 1) * D.height(D.FONT_SMALL), c) end
end

function Screen:keepText()
    local names = {}
    for _, g in ipairs(Screen.LOCKS) do
        if self.locks and self.locks[g[1]] then table.insert(names, T(g[2], g[3])) end
    end
    if #names == 0 then return T("UI_RVFCreator_keepNothing", "Keep: nothing") end
    if #names > 1 then return T("UI_RVFCreator_keepMany", "Keep: %1 parts", #names) end
    return names[1]
end

function Screen:toggleLock(id)
    self.locks = self.locks or {}
    self.locks[id] = not self.locks[id] or nil
end

function Screen:drawMenu(at, items)
    local h = D.height(D.FONT_SMALL) + sz(14)
    local w = at.w
    for _, i in ipairs(items) do w = math.max(w, D.width(D.FONT_SMALL, i.label) + sz(40)) end
    local y = at.y - #items * h - sz(8)
    D.rect(self, at.x, y, w, #items * h, col.panel, 0.98)
    for n, i in ipairs(items) do
        local iy = y + (n - 1) * h
        local hot = self:tap(at.x, iy, w, h, i.key, i.method, i.arg)
        if hot or i.on then D.rect(self, at.x, iy, w, h, hot and col.rowHover or col.select) end
        if i.on then D.rect(self, at.x, iy, 3, h, col.accent) end
        D.text(self, i.label, at.x + sz(14), iy + sz(7), (hot or i.on) and col.text or col.dim)
    end
    D.border(self, at.x, y, w, #items * h, col.line)
end

function Screen:drawMenus(f)
    if self.lockMenu and f.keep then
        local items = {}
        for _, g in ipairs(Screen.LOCKS) do
            table.insert(items, { key = "lock:" .. g[1], label = T(g[2], g[3]), on = self.locks and self.locks[g[1]], method = "toggleLock", arg = g[1] })
        end
        self:drawMenu(f.keep, items)
    end
    if self.poseMenu and f.poses then
        local items = {}
        for _, p in ipairs(Screen.POSES) do
            table.insert(items, { key = "pose:" .. p.id, label = T("UI_RVFCreator_pose_" .. p.id, p.label), on = p.id == (self.pose or "idle"), method = "pickPose", arg = p.id })
        end
        self:drawMenu(f.poses, items)
    end
end

function Screen:prerender()
    local f = self.f
    self.zones = {}
    self.clip = nil
    D.rect(self, 0, -self:getY(), self.width, self.height + self:getY(), col.bg, 1)
    self:drawStage(f)
    D.panel(self, f.left.x, f.left.y, f.left.w, f.left.h)
    D.panel(self, f.right.x, f.right.y, f.right.w, f.right.h)
    self:drawTop(f)
    if self.saved then
        D.text(self, T("UI_RVFCreator_presets", "Saved characters"), f.left.x + f.pad, f.left.y + f.Y(20), col.text, D.FONT_LARGE)
    elseif self.view == "look" then
        self:drawLookHead(f)
    end
    if self.view == "look" then self:drawWearHead(f) else self:drawJobHeads(f) end
    self:drawBoxes()
    self:drawStageButtons(f)
    self:drawBottom(f)
end

function Screen:drawTip(card)
    local w = sz(360)
    local lh = D.height(D.FONT_SMALL)
    local pad = sz(12)
    local blocks, h = {}, pad * 2 + D.height(D.FONT_MEDIUM)
    for _, l in ipairs(card.lines or {}) do
        local text = D.wrap(l[2] or "", D.FONT_SMALL, w - 2 * pad - sz(90))
        table.insert(blocks, { label = l[1], text = text, colour = l[3] })
        h = h + #text * lh + sz(4)
    end
    if #blocks == 0 then w = D.width(D.FONT_MEDIUM, card.title or "") + 2 * pad end
    if #blocks > 0 then h = h + sz(6) end
    local x, y = self:getMouseX() + sz(22), self:getMouseY() + sz(18)
    if x + w > self.width - 8 then x = self:getMouseX() - w - sz(14) end
    y = math.max(8, math.min(y, self.height - h - 8))
    D.rect(self, x, y, w, h, col.bg, 0.97)
    D.border(self, x, y, w, h, col.line)
    local cost = card.cost and S.pointsText(card.cost)
    local cw = cost and D.width(D.FONT_SMALL, cost) + sz(10) or 0
    D.text(self, D.fit(card.title or "", D.FONT_MEDIUM, w - 2 * pad - cw + 1), x + pad, y + pad, col.text, D.FONT_MEDIUM)
    if cost then D.textRight(self, cost, x + w - pad, y + pad + sz(5), S.costColour(card.cost)) end
    local ty = y + pad + D.height(D.FONT_MEDIUM) + sz(6)
    for _, b in ipairs(blocks) do
        D.text(self, b.label, x + pad, ty, col.dim)
        for _, line in ipairs(b.text) do
            D.text(self, line, x + pad + sz(90), ty, b.colour or col.text)
            ty = ty + lh
        end
        ty = ty + sz(4)
    end
end

function Screen:render()
    self.liveSeen = {}
    for _, pane in pairs(self.panes) do pane:draw(self, self.hover) end
    self.clip = nil
    self:placeLive()
    self:drawMenus(self.f)
    local h = self.hover
    if h and h.card and not h.item and not h.inPlace then self:drawTip(h.card) end
end

function Screen:onMouseWheel(del)
    local mx, my = self:getMouseX(), self:getMouseY()
    local s = self.f.stage
    if D.inside(mx, my, s.x, s.y, s.w, s.h) then
        self:zoomBy(-del)
        return true
    end
    local pane = self:paneAt(mx, my)
    if pane then pane:wheel(del) end
    return true
end

function Screen:randomise()
    self:endTry()
    local P = C.Presets
    local keep = {}
    local any = false
    for _, g in ipairs(Screen.LOCKS) do
        if self.locks and self.locks[g[1]] then keep[g[1]] = true; any = true end
    end
    local before = any and P.capture("-") or nil
    C.History.busy = true
    local ok, err = pcall(function()
        M.randomLook()
        if before then M.setFemale(before.female == "1") end
        if not keep.body then
            local tones = C.Tones.list()
            if tones then C.Tones.set(tones[ZombRand(#tones) + 1]) end
            local ready = {}
            for _, b in ipairs(C.Body.builds()) do
                if b.ready and b.build ~= C.Body.GAME then table.insert(ready, b.build) end
            end
            local facesDiffer = keep.face and not C.Body.showsOurBody()
            if #ready > 0 and not facesDiffer then C.Body.set(ready[ZombRand(#ready) + 1]) end
        end
        local heads = C.Body.heads()
        if not keep.face and #heads > 0 then
            C.Body.pickHead(heads[ZombRand(#heads) + 1].id)
        elseif not keep.face and C.Looks.available() then
            local faces = {}
            for _, o in ipairs(C.Looks.faces()) do
                if not o.photo or self.panes.left.facePhoto then table.insert(faces, o) end
            end
            if #faces > 0 then C.Looks.setFace(faces[ZombRand(#faces) + 1].name) end
        end
        if not keep.face and C.Face.usingFace() then C.Face.randomise() end
        if before then P.apply(before, keep) end
    end)
    C.History.busy = false
    if not ok then C.log("randomise failed: " .. tostring(err)) end
    C.Body.apply()
    self:setPose("idle")
    self:syncNames()
    self:changed()
end

function Screen:press(zone)
    if not zone.method then return end
    getSoundManager():playUISound("UIActivateButton")
    local ok, err = pcall(self[zone.method], self, zone.arg)
    if not ok then C.log(zone.key .. " failed: " .. tostring(err)) end
end

function Screen:onMouseDown(x, y)
    local zone = self:zoneAt(x, y)
    if zone and zone.key ~= "keep" and zone.method ~= "toggleLock" then self.lockMenu = nil end
    if zone and zone.key ~= "poses" then self.poseMenu = nil end
    if zone then self:press(zone) return true end
    self.lockMenu, self.poseMenu = nil, nil
    for _, pane in pairs(self.panes) do
        if pane.h > 0 and pane:thumbAt(x, y) then
            pane.held = true
            self.barDrag = { pane = pane, y = y, scroll = pane.scroll }
            return true
        end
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

function Screen:onMouseMove()
    local d = self.barDrag
    if d then d.pane:drag(d.scroll, self:getMouseY() - d.y) end
end

function Screen:onMouseMoveOutside()
    self:onMouseMove()
end

function Screen:onMouseUp()
    if self.barDrag then self.barDrag.pane.held = nil end
    self.barDrag = nil
end

function Screen:onMouseUpOutside()
    self:onMouseUp()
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
    local ok, why = M.canPlay()
    if not ok then
        self:flash(why == "implants" and T("UI_RVFCreator_implantsOver", "These implants are more than this body can carry. Take one out, or raise Fitness or Strength.")
            or T("UI_RVFCreator_overBudgetTip", "You've spent more points than you have. Drop a good trait or take a bad one."))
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
