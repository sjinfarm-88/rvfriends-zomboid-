require "ISUI/ISPanel"
require "ISUI/ISUI3DModel"
require "RVFCreator/Core"
require "RVFCreator/Draw"
require "RVFCreator/Widgets"
require "RVFCreator/Looks"
require "RVFCreator/Mirror"
require "RVFCreator/Face"
require "RVFCreator/FaceKit"
require "RVFCreator/Sections"
require "RVFCreator/Live"

local C = RVFCreator
local D = C.Draw
local W = C.Widgets
local L = C.Looks
local Mi = C.Mirror
local Fc = C.Face
local FK = C.FaceKit
local col = C.color
local T = C.text

local MirrorWindow = ISPanel:derive("RVFCreatorMirror")
C.MirrorWindow = MirrorWindow
C.Live.addTo(MirrorWindow)

local sz = D.px
local PAD, HEAD, FOOT, STAGE, SB = 14, 44, 58, 300, 10

table.insert(D.measures, function() PAD, HEAD, FOOT, STAGE, SB = sz(14), sz(44), sz(58), sz(300), sz(10) end)

MirrorWindow.TABS = {
    { id = "hair", label = "UI_RVFCreator_mirrorTab_hair", fallback = "Hair" },
    { id = "beard", label = "UI_RVFCreator_mirrorTab_beard", fallback = "Beard", male = true },
    { id = "colour", label = "UI_RVFCreator_mirrorTab_colour", fallback = "Colour" },
    { id = "kit", label = "UI_RVFCreator_ourFaces", fallback = "Our faces" },
    { id = "skin", label = "UI_RVFCreator_skinDetails", fallback = "Lines and scars" },
    { id = "makeup", label = "UI_RVFCreator_makeupTab", fallback = "Makeup and marks" },
    { id = "face", label = "UI_RVFCreator_mirrorTab_face", fallback = "Face", spncc = true },
    { id = "details", label = "UI_RVFCreator_mirrorTab_markings", fallback = "Markings", spncc = true },
    { id = "body", label = "UI_RVFCreator_buildTitle", fallback = "Build", builds = true },
}

MirrorWindow.REASONS = {
    off = "The mirror is switched off on this server.",
    noMirror = "Stand by a mirror or carry one.",
    wait = "Give it a few seconds before trying again.",
    style = "That style isn't allowed.",
    colour = "That colour isn't allowed.",
    face = "That face isn't available.",
    kit = "That face isn't available.",
    detail = "That marking isn't available.",
    body = "That build isn't available.",
    scissors = "You need scissors to cut your hair.",
    razor = "You need a razor or scissors for your beard.",
    dye = "You need hair dye.",
}

local function colourOf(c)
    return c and { r = c:getRedFloat(), g = c:getGreenFloat(), b = c:getBlueFloat() } or nil
end

local function sameColour(a, b)
    return a and b and math.abs(a.r - b.r) < 0.01 and math.abs(a.g - b.g) < 0.01 and math.abs(a.b - b.b) < 0.01
end

local function hsv(h, s, v)
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local m = i % 6
    if m == 0 then return { r = v, g = t, b = p } elseif m == 1 then return { r = q, g = v, b = p }
    elseif m == 2 then return { r = p, g = v, b = t } elseif m == 3 then return { r = p, g = q, b = v }
    elseif m == 4 then return { r = t, g = p, b = v } end
    return { r = v, g = p, b = q }
end

local function styleLabel(id, prefix, none)
    if id == "" then return T(none) end
    return T(prefix .. id, id)
end

local function sex(player)
    return player:isFemale() and "F" or "M"
end

function MirrorWindow.builds(player)
    local out = { { id = "game", label = T("UI_RVFCreator_build_game", "Game body") } }
    if type(RVFBodyModel_model) ~= "function" then return out end
    local sm = getScriptManager()
    for _, build in ipairs({ "Slim", "Average", "Athletic", "Heavy", "ElfSlender" }) do
        local id = sex(player) .. "_" .. build
        if sm.getModelScript and sm:getModelScript("RVFBodyModel_" .. id) then
            table.insert(out, { id = id, label = T("UI_RVFCreator_build_" .. build, build) })
        end
    end
    return out
end

function MirrorWindow.currentLook(player)
    local hv = player:getHumanVisual()
    local look = { hair = hv:getHairModel() or "", beard = hv:getBeardModel() or "", colour = colourOf(hv:getHairColor()), details = {} }
    local data = player:getModData().SPNCharCustom
    if data then
        look.face = data.face and data.face.name or nil
        for _, d in ipairs(data.bodyDetails or {}) do table.insert(look.details, d.name) end
    end
    local rec = RVFBody and RVFBody.Client and RVFBody.Client.lookOf and RVFBody.Client.lookOf(player)
    look.body = rec and rec.body or "game"
    look.kit = Fc.encode(FK.clean(player:getModData()[FK.KEY]))
    return look
end

local function copyLook(look)
    local out = {}
    for k, v in pairs(look) do out[k] = v end
    out.details = {}
    for i, n in ipairs(look.details or {}) do out.details[i] = n end
    return out
end

local function sortedOptions(options, picked)
    local out = {}
    for name, v in pairs(options or {}) do
        if not v.locked then
            table.insert(out, { name = name, label = L.label(v.display, name), sort = v.sort or "b", id = v.id, texture = v.texture,
                photo = L.isPhoto(v.id), picked = picked[name] == true })
        end
    end
    table.sort(out, function(a, b)
        if a.sort ~= b.sort then return a.sort < b.sort end
        return a.label < b.label
    end)
    return out
end

function MirrorWindow.open(player)
    if MirrorWindow.instance then MirrorWindow.instance:close() end
    D.setSize()
    local w = math.min(sz(940), getCore():getScreenWidth() - sz(40))
    local h = math.min(sz(640), getCore():getScreenHeight() - sz(40))
    local o = MirrorWindow:new((getCore():getScreenWidth() - w) / 2, (getCore():getScreenHeight() - h) / 2, w, h, player)
    o:initialise()
    o:instantiate()
    o:addToUIManager()
    o:setWantKeyEvents(true)
    o:setAlwaysOnTop(true)
    MirrorWindow.instance = o
    C.logWindow("mirror window", true)
    return o
end

function MirrorWindow:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.background = false
    o.moveWithMouse = true
    o.scroll = 0
    o.rows = {}
    o.tab = "hair"
    o.hue = 0.08
    o.start = MirrorWindow.currentLook(player)
    o.look = copyLook(o.start)
    return o
end

function MirrorWindow:createChildren()
    self.desc = SurvivorFactory.CreateSurvivor(SurvivorType.Neutral, self.player:isFemale())
    self.avatar = ISUI3DModel:new(PAD, HEAD, STAGE, self.height - HEAD - FOOT)
    self:addChild(self.avatar)
    self.avatar:setState("idle")
    self.avatar:setDirection(IsoDirections.S)
    self.avatar:setIsometric(false)
    self:dress()
    self.avatar.onMouseDown = function(_, x) self.turning = x; self.turnAccum = 0; return true end
    self.avatar.onMouseMove = function(_, dx) self:turn(dx) end
    self.avatar.onMouseMoveOutside = function(_, dx) self:turn(dx) end
    self.avatar.onMouseUp = function() self.turning = nil; return true end
    self.avatar.onMouseUpOutside = function() self.turning = nil end
    self:rebuild()
end

function MirrorWindow:liveSurvivor()
    return self.desc
end

function MirrorWindow:turn(dx)
    if not self.turning then return end
    self.turnAccum = (self.turnAccum or 0) + (dx or 0)
    while math.abs(self.turnAccum) >= sz(24) do
        local dir = self.avatar:getDirection()
        self.avatar:setDirection(self.turnAccum > 0 and dir:RotLeft() or dir:RotRight())
        self.turnAccum = self.turnAccum - (self.turnAccum > 0 and sz(24) or -sz(24))
    end
end

function MirrorWindow:spnccTypes()
    local types = {}
    local d = self.player:getDescriptor()
    for _, v in pairs(Mi.faces(d)) do if v.id then types[v.id] = true end end
    for _, v in pairs(Mi.details(d)) do if v.id then types[v.id] = true end end
    return types
end

local function wearPreview(desc, id, texture)
    if not id or id == "" then return end
    local item = instanceItem(id)
    if not item then return end
    local visual = item:getVisual()
    if visual and texture then
        visual:setBaseTexture(texture)
        visual:setTextureChoice(texture)
    end
    desc:setWornItem(item:getBodyLocation(), item)
end

function MirrorWindow:dress()
    local desc, look = self.desc, self.look
    local hv = desc:getHumanVisual()
    hv:copyFrom(self.player:getHumanVisual())
    hv:setHairModel(look.hair)
    hv:setBeardModel(look.beard)
    if look.colour then
        hv:setHairColor(ImmutableColor.new(look.colour.r, look.colour.g, look.colour.b, 1))
        hv:setBeardColor(ImmutableColor.new(look.colour.r, look.colour.g, look.colour.b, 1))
    end
    local skip = self.spncc and self:spnccTypes() or {}
    local worn = desc:getWornItems()
    worn:clear()
    local mine = self.player:getWornItems()
    for i = 0, mine:size() - 1 do
        local w = mine:get(i)
        local item = w:getItem()
        if item and not skip[item:getFullType()] and not FK.isKitItem(item:getFullType()) then desc:setWornItem(w:getLocation(), item) end
    end
    for _, piece in ipairs(FK.pieces(Fc.decode(look.kit), self.player:isFemale(), FK.toneOf(hv), FK.wearsOwnSkin(self.player:getHumanVisual()))) do
        local item = FK.makeItem(piece)
        if item then desc:setWornItem(item:getBodyLocation(), item) end
    end
    if self.spncc then
        local d = self.player:getDescriptor()
        local faces = Mi.faces(d)
        local face = look.face and faces[look.face]
        if face then wearPreview(desc, face.id, face.texture) end
        local details = Mi.details(d)
        for _, name in ipairs(look.details) do
            local e = details[name]
            if e then wearPreview(desc, e.id, e.texture) end
        end
    end
    self.pendingModel = nil
    if type(RVFBodyModel_model) == "function" and look.body and look.body ~= "game" then
        local model = RVFBodyModel_model(look.body)
        hv:setForceModel(model)
        if not model then self.pendingModel = look.body end
    else
        hv:setForceModel(nil)
    end
    self.avatar:setSurvivorDesc(desc)
    for _, m in ipairs(self.livePool or {}) do m.stale = true end
end

function MirrorWindow:changes()
    local s, l = self.start, self.look
    local out, any = {}, false
    if l.hair ~= s.hair then out.hair = l.hair; any = true end
    if l.beard ~= s.beard then out.beard = l.beard; any = true end
    if l.colour and not sameColour(l.colour, s.colour) then out.colour = l.colour; any = true end
    if l.face and l.face ~= s.face then out.face = l.face; any = true end
    if table.concat(l.details, "|") ~= table.concat(s.details, "|") then out.details = l.details; any = true end
    if l.body ~= s.body then out.body = l.body; any = true end
    if l.kit ~= s.kit then out.faceKit = Fc.decode(l.kit) or { face = 0 }; any = true end
    return any and out or nil
end

function MirrorWindow:visibleTabs()
    self.spncc = Mi.spnccData() ~= nil
    local out = {}
    for _, t in ipairs(MirrorWindow.TABS) do
        local ok = true
        if t.male and self.player:isFemale() then ok = false end
        if t.spncc and not self.spncc then ok = false end
        if t.builds and #MirrorWindow.builds(self.player) < 2 then ok = false end
        if ok then table.insert(out, t) end
    end
    return out
end

function MirrorWindow:pick(field, value)
    self.look[field] = value
    self:dress()
    self:rebuild()
end

function MirrorWindow:styleRows(female, beard)
    local list = beard and getAllBeardStyles() or getAllHairStyles(female)
    local current = beard and self.look.beard or self.look.hair
    local tiles = {}
    for i = 0, list:size() - 1 do
        local id = list:get(i)
        local style = not beard and (female and getHairStylesInstance():FindFemaleStyle(id) or getHairStylesInstance():FindMaleStyle(id))
        if beard or not (style and style:isNoChoose()) then
            local label = beard and styleLabel(id, "IGUI_Beard_", "IGUI_Beard_None") or styleLabel(id, "IGUI_Hair_", "IGUI_Hair_Bald")
            table.insert(tiles, { key = (beard and "beard:" or "hair:") .. id, label = label, oneLine = true, live = { kind = beard and "beard" or "hair", id = id },
                picked = id == current, click = function() self:pick(beard and "beard" or "hair", id) end })
        end
    end
    return { W.grid(tiles, 104, 126) }
end

function MirrorWindow:colourRows()
    local rows = {}
    local tiles = {}
    local list = self.player:getDescriptor():getCommonHairColor()
    for i = 0, list:size() - 1 do
        local c = colourOf(list:get(i))
        table.insert(tiles, { key = "hc:" .. i, colour = c, picked = sameColour(c, self.look.colour) or false, click = function() self:pick("colour", c) end })
    end
    table.insert(rows, W.header(T("UI_RVFCreator_natural", "Natural")))
    table.insert(rows, W.grid(tiles, 34, 34))
    table.insert(rows, W.header(T("UI_RVFCreator_anyColour", "Any colour")))
    table.insert(rows, W.picker(self.hue, self.look.colour, hsv, function(h) self.hue = h; self:rebuild() end,
        function(c) self:pick("colour", c) end))
    return rows
end

function MirrorWindow:faceRows()
    local all = sortedOptions(Mi.faces(self.player:getDescriptor()), { [self.look.face or ""] = true })
    local game, photo = {}, {}
    for _, o in ipairs(all) do table.insert(o.photo and photo or game, o) end
    local rows = {}
    if #photo > 0 then
        table.insert(rows, W.chips({
            { key = "faces:game", label = T("UI_RVFCreator_gameStyle", "Game style (%1)", #game), on = not self.photo, click = function() self.photo = false; self.scroll = 0; self:rebuild() end },
            { key = "faces:photo", label = T("UI_RVFCreator_photoStyle", "Photo style (%1)", #photo), on = self.photo == true, click = function() self.photo = true; self.scroll = 0; self:rebuild() end },
        }))
    end
    local tiles = {}
    for _, o in ipairs(self.photo and photo or game) do
        local tex = L.texture(o)
        table.insert(tiles, { key = "face:" .. o.name, label = o.label, face = tex, backing = tex and col.row or nil, big = not tex and string.upper(string.sub(o.label, 1, 1)) or nil,
            picked = o.picked, flag = o.photo, click = function() self:pick("face", o.name) end })
    end
    table.insert(rows, W.grid(tiles, 92, 112))
    return rows
end

function MirrorWindow:kitLook()
    return Fc.decode(self.look.kit) or { face = 0, brows = 0 }
end

function MirrorWindow:pickKit(field, value)
    local look = self:kitLook()
    if look.face == 0 and (field == "brows" or field == "eyes") then return end
    look[field] = value
    if field == "face" and value > 0 and not look.eyeL then
        local e = FK.EYE_COLOURS[2]
        look.eyeL = { r = e.r, g = e.g, b = e.b }
        look.eyeR = look.eyeL
        look.brows = 1
        local hair = self.look.colour or { r = 0.3, g = 0.2, b = 0.1 }
        look.browColour = { r = hair.r * 0.85, g = hair.g * 0.85, b = hair.b * 0.85 }
    end
    if field == "eyes" then look.eyeL = value; look.eyeR = value end
    self:pick("kit", FK.isEmpty(look) and "" or Fc.encode(look))
end

function MirrorWindow:faceEditor()
    local female = self.player:isFemale()
    local tone = FK.toneOf(self.player:getHumanVisual()) + 1
    return {
        get = function(field) return self:kitLook()[field] end,
        set = function(field, value) self:pickKit(field, value) end,
        base = function()
            local face = self:kitLook().face
            return Fc.faceTexture(face > 0 and face or 1, female, tone)
        end,
        tone = function() return tone end,
        ageMax = function()
            local rec = RVFBody and RVFBody.Client and RVFBody.Client.get and RVFBody.Client.get(self.player)
            return rec and C.Sections.AGELESS[rec.heritage] and 1 or #FK.AGES
        end,
    }
end

function MirrorWindow:kitRows()
    local female = self.player:isFemale()
    local tone = FK.toneOf(self.player:getHumanVisual()) + 1
    local look = self:kitLook()
    local rows = { W.note(T("UI_RVFCreator_kitNote", "Our own faces, drawn to match the game's look and your skin tone. Picking one takes off the face from the other tab.")) }
    local tiles = { { key = "kitface:0", label = T("UI_RVFCreator_kitOff", "Off"), big = "-", picked = look.face == 0, click = function() self:pickKit("face", 0) end } }
    for i, name in ipairs(female and FK.FACES.F or FK.FACES.M) do
        table.insert(tiles, { key = "kitface:" .. i, label = T("UI_RVFCreator_kitFace_" .. name, name), face = Fc.faceTexture(i, female, tone), backing = col.row,
            picked = look.face == i, click = function() self:pickKit("face", i) end })
    end
    table.insert(rows, W.grid(tiles, 92, 112))
    if look.face == 0 then return rows end
    local eyes = {}
    for i, e in ipairs(FK.EYE_COLOURS) do
        local c = { r = e.r, g = e.g, b = e.b }
        table.insert(eyes, { key = "eye:" .. i, colour = c, picked = sameColour(c, look.eyeL) or false, click = function() self:pickKit("eyes", c) end })
    end
    table.insert(rows, W.header(T("UI_RVFCreator_eyes", "Eye colour")))
    table.insert(rows, W.grid(eyes, 34, 34))
    local base = Fc.faceTexture(look.face, female, tone)
    local brows = { { key = "kitbrow:0", label = T("UI_RVFCreator_none", "nothing"), face = base, picked = look.brows == 0, click = function() self:pickKit("brows", 0) end } }
    for i, name in ipairs(FK.BROWS) do
        table.insert(brows, { key = "kitbrow:" .. i, label = T("UI_RVFCreator_kitBrow_" .. name, name), face = base,
            layers = { { tex = Fc.browTexture(i, female), tint = look.browColour } }, picked = look.brows == i, click = function() self:pickKit("brows", i) end })
    end
    table.insert(rows, W.header(T("UI_RVFCreator_brows", "Eyebrows")))
    table.insert(rows, W.grid(brows, 92, 112))
    return rows
end

function MirrorWindow:detailRows()
    local on = {}
    for _, n in ipairs(self.look.details) do on[n] = true end
    local tiles = {}
    for _, o in ipairs(sortedOptions(Mi.details(self.player:getDescriptor()), on)) do
        local tex = L.texture(o)
        table.insert(tiles, { key = "detail:" .. o.name, label = o.label, tex = tex, texSize = 64, big = not tex and string.upper(string.sub(o.label, 1, 1)) or nil,
            picked = o.picked, click = function()
                local list = {}
                for _, n in ipairs(self.look.details) do if n ~= o.name then table.insert(list, n) end end
                if not on[o.name] then table.insert(list, o.name) end
                table.sort(list)
                self:pick("details", list)
            end })
    end
    return { W.note(T("UI_RVFCreator_mirrorDetails", "Click a marking to add or remove it.")), W.grid(tiles, 92, 112) }
end

function MirrorWindow:bodyRows()
    local tiles = {}
    for _, b in ipairs(MirrorWindow.builds(self.player)) do
        table.insert(tiles, { key = "build:" .. b.id, label = b.label, big = string.upper(string.sub(b.label, 1, 1)), picked = self.look.body == b.id,
            click = function() self:pick("body", b.id) end })
    end
    return { W.grid(tiles, 84, 76) }
end

function MirrorWindow:rebuild()
    self.tabs = self:visibleTabs()
    local still = false
    for _, t in ipairs(self.tabs) do if t.id == self.tab then still = true end end
    if not still then self.tab = self.tabs[1] and self.tabs[1].id or "hair" end
    local female = self.player:isFemale()
    local build = {
        hair = function() return self:styleRows(female, false) end,
        beard = function() return self:styleRows(female, true) end,
        colour = function() return self:colourRows() end,
        kit = function() return self:kitRows() end,
        face = function() return self:faceRows() end,
        details = function() return self:detailRows() end,
        skin = function() return C.Sections.faceDetails(self, self:faceEditor()) end,
        makeup = function() return C.Sections.makeup(self, self:faceEditor()) end,
        body = function() return self:bodyRows() end,
    }
    local ok, rows = pcall(build[self.tab])
    if not ok then
        C.log("mirror page " .. self.tab .. " failed: " .. tostring(rows))
        rows = {}
    end
    self.rows = rows
    self:measure()
end

function MirrorWindow:listArea()
    local x = PAD + STAGE + PAD
    local y = math.max(HEAD, D.rowsBottom(self:tabRects())) + sz(8)
    return x, y, self.width - x - PAD - SB - sz(4), self.height - y - FOOT
end

function MirrorWindow:measure()
    local _, _, w = self:listArea()
    local total = 0
    for _, r in ipairs(self.rows) do
        if r.measure then r.h = r.measure(w) end
        total = total + (r.h or 0)
    end
    self.contentHeight = total
    local _, _, _, lh = self:listArea()
    self.scroll = math.max(0, math.min(math.max(0, total - lh), self.scroll or 0))
end

function MirrorWindow:targetAt(mx, my)
    local lx, ly, lw, lh = self:listArea()
    if not D.inside(mx, my, lx, ly, lw, lh) then return nil end
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if my >= y and my < y + r.h then
            if r.hit then return r.hit(mx - lx, my - y, lw), r end
            return nil, r
        end
        y = y + r.h
    end
end

function MirrorWindow:tabRects()
    local out = {}
    for _, t in ipairs(self.tabs or {}) do
        local label = T(t.label, t.fallback)
        table.insert(out, { tab = t.id, label = label, y = HEAD + sz(4), w = D.width(D.FONT_SMALL, label) + sz(20), h = D.height(D.FONT_SMALL) + sz(10) })
    end
    return D.wrapRow(out, PAD + STAGE + PAD, self.width - PAD, sz(6))
end

function MirrorWindow:buttonRects()
    local y = self.height - FOOT + sz(12)
    return {
        save = { x = self.width - PAD - sz(150), y = y, w = sz(150), h = sz(34) },
        cancel = { x = self.width - PAD - sz(150) - sz(10) - sz(110), y = y, w = sz(110), h = sz(34) },
        reset = { x = self.width - PAD - sz(150) - sz(10) - sz(110) - sz(10) - sz(110), y = y, w = sz(110), h = sz(34) },
    }
end

function MirrorWindow:update()
    ISPanel.update(self)
    if self.pendingModel and RVFBodyModel_model(self.pendingModel) then self:dress() end
    if self.waiting and getTimestampMs() > self.waiting + 10000 then
        self.waiting = nil
        self:flash(T("UI_RVFCreator_mirrorNoAnswer", "The server didn't answer. Try again."), false)
    end
end

function MirrorWindow:flash(text, good)
    self.message = { text = text, good = good, until_ = getTimestampMs() + 5000 }
end

function MirrorWindow:prerender()
    D.rect(self, 0, 0, self.width, self.height, col.bg, 0.96)
    D.border(self, 0, 0, self.width, self.height, col.line)
    D.text(self, T("UI_RVFCreator_mirrorTitle", "Mirror"), PAD, sz(12), col.accent, D.FONT_MEDIUM)
    D.textRight(self, T("UI_RVFCreator_mirrorHint", "Changes show here first. Nothing changes until you save."), self.width - PAD, sz(16), col.dim)
    D.rect(self, PAD, HEAD, STAGE, self.height - HEAD - FOOT, col.panel)
end

function MirrorWindow:render()
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, r in ipairs(self:tabRects()) do
        D.chip(self, r.x, r.y, r.label, r.tab == self.tab, D.inside(mx, my, r.x, r.y, r.w, r.h))
    end
    local hover, hoverRow = self:targetAt(mx, my)
    local lx, ly, lw, lh = self:listArea()
    self.liveSeen = {}
    self:setStencilRect(lx, ly, lw, lh)
    local y = ly - self.scroll
    for _, r in ipairs(self.rows) do
        if y + r.h >= ly and y <= ly + lh then r.draw(self, lx, y, lw, r.h, r == hoverRow and hover or nil) end
        y = y + r.h
    end
    self:clearStencilRect()
    self:placeLive()
    local total = self.contentHeight or 0
    if total > lh then
        local th = math.max(sz(30), lh * lh / total)
        local ty = ly + (lh - th) * self.scroll / (total - lh)
        D.rect(self, lx + lw + sz(4), ly, SB, lh, col.row)
        D.rect(self, lx + lw + sz(4), ty, SB, th, col.dim)
    end
    local b = self:buttonRects()
    local dirty = self:changes() ~= nil
    D.button(self, b.reset.x, b.reset.y, b.reset.w, b.reset.h, T("UI_RVFCreator_mirrorReset", "Start over"), D.inside(mx, my, b.reset.x, b.reset.y, b.reset.w, b.reset.h))
    D.button(self, b.cancel.x, b.cancel.y, b.cancel.w, b.cancel.h, T("UI_RVFCreator_mirrorClose", "Close"), D.inside(mx, my, b.cancel.x, b.cancel.y, b.cancel.w, b.cancel.h))
    D.button(self, b.save.x, b.save.y, b.save.w, b.save.h, self.waiting and T("UI_RVFCreator_mirrorSaving", "Saving...") or T("UI_RVFCreator_mirrorSave", "Keep this look"),
        dirty and D.inside(mx, my, b.save.x, b.save.y, b.save.w, b.save.h), dirty)
    local text, colour
    if self.message and getTimestampMs() < self.message.until_ then
        text, colour = self.message.text, self.message.good and col.good or col.bad
    elseif Mi.needsTools() then
        text, colour = T("UI_RVFCreator_mirrorTools", "Haircuts need scissors, beards a razor, new colours hair dye."), col.dim
    end
    if text then D.text(self, D.fit(text, D.FONT_SMALL, b.reset.x - PAD * 2), PAD, b.save.y + sz(9), colour) end
end

function MirrorWindow:onMouseWheel(del)
    self.scroll = (self.scroll or 0) + del * sz(48)
    self:measure()
    return true
end

function MirrorWindow:save()
    local change = self:changes()
    if not change or self.waiting then return end
    if not Mi.nearMirror(self.player) then
        self:flash(T("UI_RVFCreator_mirror_noMirror", MirrorWindow.REASONS.noMirror), false)
        return
    end
    local missing = Mi.missing(self.player, change)
    if missing then
        self:flash(T("UI_RVFCreator_mirror_" .. missing, MirrorWindow.REASONS[missing]), false)
        return
    end
    self.waiting = getTimestampMs()
    sendClientCommand(self.player, "RVFCreator", "mirror", change)
end

function MirrorWindow:onServerReply(args)
    self.waiting = nil
    if args.ok then
        self.start = copyLook(self.look)
        self:flash(T("UI_RVFCreator_mirrorDone", "New look kept."), true)
    else
        local reason = tostring(args.reason or "")
        self:flash(T("UI_RVFCreator_mirror_" .. reason, MirrorWindow.REASONS[reason] or reason), false)
    end
end

function MirrorWindow:onMouseDown(x, y)
    for _, r in ipairs(self:tabRects()) do
        if D.inside(x, y, r.x, r.y, r.w, r.h) then
            self.tab = r.tab
            self.scroll = 0
            self:rebuild()
            return true
        end
    end
    local b = self:buttonRects()
    if D.inside(x, y, b.save.x, b.save.y, b.save.w, b.save.h) then self:save() return true end
    if D.inside(x, y, b.cancel.x, b.cancel.y, b.cancel.w, b.cancel.h) then self:close() return true end
    if D.inside(x, y, b.reset.x, b.reset.y, b.reset.w, b.reset.h) then
        self.look = copyLook(self.start)
        self:dress()
        self:rebuild()
        return true
    end
    local target = self:targetAt(x, y)
    if target and target.click then
        getSoundManager():playUISound("UIActivateButton")
        local ok, err = pcall(target.click)
        if not ok then C.log("mirror click failed: " .. tostring(err)) end
        return true
    end
    return ISPanel.onMouseDown(self, x, y)
end

function MirrorWindow:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:close() end
end

function MirrorWindow:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

function MirrorWindow:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if MirrorWindow.instance == self then
        MirrorWindow.instance = nil
        C.logWindow("mirror window", false)
    end
end

local function onWorldMenu(playerNum, context, worldobjects, test)
    if test or not Mi.enabled() then return end
    local player = getSpecificPlayer(playerNum)
    if not player or player:isDead() or not Mi.nearMirror(player) then return end
    context:addOption(T("UI_RVFCreator_mirrorOption", "Change your look in the mirror"), player, MirrorWindow.open)
end

local function onServerCommand(module, command, args)
    if module ~= "RVFCreator" or command ~= "mirrorDone" then return end
    if MirrorWindow.instance then MirrorWindow.instance:onServerReply(args or {}) end
end

Events.OnFillWorldObjectContextMenu.Add(onWorldMenu)
Events.OnServerCommand.Add(onServerCommand)

return MirrorWindow
