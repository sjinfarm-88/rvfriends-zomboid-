require "ISUI/ISPanel"
require "ISUI/ISUI3DModel"
require "RVFBody/Content"

local B = RVFBody

local TEX = {}
local function tex(name)
    if TEX[name] == nil then TEX[name] = getTexture("media/ui/RVFBody/" .. name .. ".png") or false end
    return TEX[name] or nil
end

local GL_SCALE = math.sqrt(2048)
local FIT_UNITS = 1.08
local BODY_MID = 0.49

local PART_AT = {
    Head = { 0, 0.885 }, Neck = { 0, 0.79 }, Torso_Upper = { 0, 0.70 }, Torso_Lower = { 0, 0.585 },
    Groin = { 0, 0.49 }, UpperArm_L = { 0.112, 0.68 }, ForeArm_L = { 0.13, 0.56 }, Hand_L = { 0.145, 0.45 },
    UpperLeg_L = { 0.055, 0.39 }, LowerLeg_L = { 0.05, 0.17 }, Foot_L = { 0.055, 0.035 }, UpperArm_R = { -0.112, 0.68 },
    ForeArm_R = { -0.13, 0.56 }, Hand_R = { -0.145, 0.45 }, UpperLeg_R = { -0.055, 0.39 }, LowerLeg_R = { -0.05, 0.17 },
    Foot_R = { -0.055, 0.035 },
}
local SLOT_AT = {
    brain = { 0, 0.94 }, eyes = { 0, 0.905 }, ears = { 0.06, 0.89 }, heart = { 0.022, 0.695 },
    lungs = { -0.035, 0.71 }, liver = { -0.03, 0.625 }, stomach = { 0.03, 0.62 }, kidneys = { -0.028, 0.575 },
    spine = { 0, 0.65 }, skin = { 0.075, 0.585 }, skeleton = { -0.075, 0.66 }, blood = { -0.015, 0.765 },
    power = { 0.03, 0.535 },
}
local JOINTS = {
    head = { 0, 0.93 }, neck = { 0, 0.80 }, chest = { 0, 0.70 }, waist = { 0, 0.58 }, pelvis = { 0, 0.49 },
    shL = { 0.10, 0.745 }, elL = { 0.125, 0.615 }, haL = { 0.14, 0.49 }, shR = { -0.10, 0.745 }, elR = { -0.125, 0.615 }, haR = { -0.14, 0.49 },
    hipL = { 0.05, 0.485 }, knL = { 0.05, 0.275 }, ftL = { 0.05, 0.07 }, hipR = { -0.05, 0.485 }, knR = { -0.05, 0.275 }, ftR = { -0.05, 0.07 },
}
local BONES = {
    { "head", "neck" }, { "neck", "chest" }, { "chest", "waist" }, { "waist", "pelvis" }, { "neck", "shL" }, { "shL", "elL" },
    { "elL", "haL" }, { "neck", "shR" }, { "shR", "elR" }, { "elR", "haR" }, { "pelvis", "hipL" }, { "hipL", "knL" },
    { "knL", "ftL" }, { "pelvis", "hipR" }, { "hipR", "knR" }, { "knR", "ftR" },
}
local SLOT_LAYERS = { skeleton = { bones = true, auto = true } }
local LAYERS = { "auto", "skin", "bones", "organs" }
local COLOURS = {
    bleeding = { 1.0, 0.22, 0.18 }, wound = { 1.0, 0.55, 0.25 }, bone = { 1.0, 0.85, 0.30 },
    cyber = { 0.20, 0.85, 0.80 }, bio = { 0.50, 0.85, 0.40 }, missing = { 0.55, 0.55, 0.58 }, prosthesis = { 0.40, 0.70, 1.0 },
}
local CHECKS = {
    { "bleeding", "bleeding", "bleeding" }, { "isDeepWounded", "deep", "wound" }, { "isCut", "cut", "wound" },
    { "scratched", "scratch", "wound" }, { "bitten", "bite", "wound" }, { "haveGlass", "glass", "wound" },
    { "haveBullet", "bullet", "wound" }, { "isInfectedWound", "infected", "wound" }, { "bandaged", "bandaged", nil },
    { "stitched", "stitched", nil },
}

RVFBodyFigure = ISPanel:derive("RVFBodyFigure")

local Model = ISUI3DModel:derive("RVFBodyFigureModel")

function Model:new(owner)
    local o = ISUI3DModel.new(self, 0, 0, 10, 10)
    o.owner = owner
    return o
end

local function relay(name)
    Model[name] = function(self, x, y)
        local owner = self.owner
        return owner[name](owner, x + self:getX(), y + self:getY())
    end
end
for _, name in ipairs({ "onMouseDown", "onMouseUp", "onRightMouseDown", "onRightMouseUp" }) do relay(name) end
function Model:onMouseMove(dx, dy) return self.owner:onMouseMove(dx, dy) end
function Model:onMouseMoveOutside() return true end
function Model:onMouseUpOutside() return true end
function Model:onMouseWheel(del) return self.owner:onMouseWheel(del) end

function RVFBodyFigure:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.layer = "auto"
    o.zoom, o.panX, o.panY = 1, 0, 0
    o.font = UIFont.Small
    o.backgroundColor = { r = 0.05, g = 0.055, b = 0.06, a = 0.95 }
    o.borderColor = { r = 0.3, g = 0.35, b = 0.34, a = 0.6 }
    o.markers = {}
    return o
end

function RVFBodyFigure:createChildren()
    local ok, model = pcall(function()
        local m = Model:new(self)
        self:addChild(m)
        m:setState("idle")
        m:setDirection(IsoDirections.S)
        m:setIsometric(false)
        m:setDoRandomExtAnimations(false)
        m:setCharacter(self.player)
        return m
    end)
    if ok then self.model = model else print("[RVFBody] character view unavailable: " .. tostring(model)) end
end

local function partName(id)
    local ok, n = pcall(function() return BodyPartType.getDisplayName(BodyPartType[id]) end)
    return ok and n or id
end

function RVFBodyFigure:woundsOf(part)
    local list, worst = {}, nil
    for _, c in ipairs(CHECKS) do
        if part[c[1]](part) then
            table.insert(list, getText("UI_rvfbody_w_" .. c[2]))
            if c[3] == "bleeding" or (c[3] and not worst) then worst = c[3] end
        end
    end
    if part:getBurnTime() > 0 then table.insert(list, getText("UI_rvfbody_w_burn")); worst = worst or "wound" end
    local fracture = part:getFractureTime() > 0
    if fracture then table.insert(list, getText(part:getSplintFactor() > 0 and "UI_rvfbody_w_splinted" or "UI_rvfbody_w_fracture")) end
    return list, worst, fracture
end

function RVFBodyFigure:collect(rec, limbs)
    local out = {}
    local bd = self.player:getBodyDamage()
    for id, at in pairs(PART_AT) do
        local limb = limbs and limbs[id]
        local part = BodyPartType[id] and bd:getBodyPart(BodyPartType[id])
        if limb and limb.cut then
            local key = limb.prosthesis and "prosthesis" or "missing"
            table.insert(out, { at = at, colour = COLOURS[key], title = partName(id), lines = { getText(limb.prosthesis and "UI_rvfbody_w_prosthesis" or "UI_rvfbody_w_missing") }, layers = { auto = true, skin = true, bones = true } })
        elseif part then
            local lines, worst, fracture = self:woundsOf(part)
            if #lines > 0 then
                local colour = COLOURS[worst or (fracture and "bone") or "wound"] or COLOURS.wound
                table.insert(out, { at = at, colour = colour, title = partName(id), lines = lines, pulse = worst == "bleeding",
                    layers = { auto = true, skin = worst ~= nil, bones = fracture, organs = false } })
            end
        end
    end
    for slotId, e in pairs(rec.slots) do
        local def = B.implants[e.item]
        local at = SLOT_AT[slotId]
        if def and at then
            local state = e.off and getText("UI_rvfbody_stateSwitchedOff", "") or (B.isWorking(e) and getText("UI_rvfbody_w_working") or getText("UI_rvfbody_w_notWorking"))
            table.insert(out, { at = at, colour = COLOURS[def.kind], title = getItemNameFromFullType(e.item), lines = { getText("UI_rvfbody_slot_" .. slotId), state },
                layers = SLOT_LAYERS[slotId] or { organs = true, auto = true } })
        end
    end
    for organ, dmg in pairs(rec.organs or {}) do
        if SLOT_AT[organ] and not rec.slots[organ] then
            table.insert(out, { at = SLOT_AT[organ], colour = COLOURS.wound, title = getText("UI_rvfbody_slot_" .. organ),
                lines = { getText("UI_rvfbody_stateBruised", tostring(math.floor(dmg + 0.5)) .. "%") }, layers = { organs = true, auto = true } })
        end
    end
    return out
end

function RVFBodyFigure:barHeight()
    return math.max(26, getTextManager():getFontHeight(self.font) + 10)
end

function RVFBodyFigure:view()
    local h = self.height - self:barHeight()
    local ppu = h * self.zoom / FIT_UNITS
    return self.width / 2, h / 2, ppu
end

function RVFBodyFigure:toScreen(at)
    local cx, cy, ppu = self:view()
    return cx + (at[1] + self.panX) * ppu, cy - (at[2] - BODY_MID + self.panY) * ppu
end

function RVFBodyFigure:placeModel()
    local m = self.model
    if not m then return end
    local h = self.height - self:barHeight()
    if m.width ~= self.width or m.height ~= h then
        m:setX(0)
        m:setY(0)
        m:setWidth(self.width)
        m:setHeight(h)
    end
    local key = self.zoom .. "," .. self.panX .. "," .. self.panY
    if self.modelKey == key then return end
    self.modelKey = key
    m:setZoom(25 - FIT_UNITS * GL_SCALE / (2 * self.zoom))
    local yOff = self.panY - BODY_MID
    if math.abs(yOff) < 0.0001 then yOff = 0.0001 end
    m:setYOffset(yOff)
    m:setXOffset(self.panX)
    if m:getDirection() ~= IsoDirections.S then m:setDirection(IsoDirections.S) end
end

function RVFBodyFigure:prerender()
    ISPanel.prerender(self)
    self:placeModel()
end

function RVFBodyFigure:drawBones()
    local c = COLOURS.bone
    for _, b in ipairs(BONES) do
        local x1, y1 = self:toScreen(JOINTS[b[1]])
        local x2, y2 = self:toScreen(JOINTS[b[2]])
        self:drawLine(nil, x1, y1, x2, y2, 1, 0.75, c[1], c[2], c[3])
    end
    for _, at in pairs(JOINTS) do
        local x, y = self:toScreen(at)
        self:drawRect(x - 2, y - 2, 4, 4, 0.9, c[1], c[2], c[3])
    end
end

function RVFBodyFigure:drawOrganRings(rec)
    local glow = tex("Glow")
    local _, _, ppu = self:view()
    local r = math.max(8, ppu * 0.022)
    for slotId, at in pairs(SLOT_AT) do
        if not rec.slots[slotId] and not (rec.organs and rec.organs[slotId]) and glow then
            local x, y = self:toScreen(at)
            self:drawTextureScaled(glow, x - r, y - r, r * 2, r * 2, 0.35, 0.75, 0.75, 0.8)
        end
    end
end

function RVFBodyFigure:render()
    self:setStencilRect(0, 0, self.width, self.height)
    local rec = B.Client.get(self.player) or B.newRecord()
    local inner = self.layer == "bones" or self.layer == "organs"
    if not self.model then
        self:drawTextCentre(getText("UI_rvfbody_noModel"), self.width / 2, (self.height - self:barHeight()) / 2, 0.62, 0.60, 0.56, 1, self.font)
    end
    if inner then self:drawRect(0, 0, self.width, self.height - self:barHeight(), 0.6, 0.03, 0.035, 0.04) end
    if self.layer == "bones" then self:drawBones() end
    if self.layer == "organs" then self:drawOrganRings(rec) end
    self.markers = {}
    local glow = tex("Glow")
    local pulse = 0.65 + 0.35 * math.sin(getTimestampMs() / 220)
    for _, m in ipairs(self:collect(rec, B.tocLimbs(self.player))) do
        if m.layers[self.layer] then
            local mx, my = self:toScreen(m.at)
            local r = 14 + 6 * self.zoom
            local a = m.pulse and pulse or 0.85
            if glow then self:drawTextureScaled(glow, mx - r, my - r, r * 2, r * 2, a, m.colour[1], m.colour[2], m.colour[3]) end
            self:drawRect(mx - 2, my - 2, 4, 4, 1, m.colour[1], m.colour[2], m.colour[3])
            m.x, m.y = mx, my
            table.insert(self.markers, m)
        end
    end
    local pinned
    for _, m in ipairs(self.markers) do
        if m.title == self.pinned then pinned = m end
    end
    if self.hover then
        for _, m in ipairs(self.markers) do
            if m.title == self.hover.title then self.hover = m end
        end
    end
    local show = pinned or self.hover
    if show then self:drawFan(show, show == pinned) end
    self:drawLayerButtons()
    self:clearStencilRect()
    self:drawRectBorder(0, 0, self.width, self.height, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b)
end

function RVFBodyFigure:drawFan(m, pinned)
    local tm = getTextManager()
    local step = tm:getFontHeight(self.font) + 4
    local wide = tm:MeasureStringX(self.font, m.title)
    for _, line in ipairs(m.lines) do wide = math.max(wide, tm:MeasureStringX(self.font, line)) end
    local right = m.x < self.width / 2
    local edge = right and math.min(self.width - wide - 10, m.x + 60) or math.max(wide + 10, m.x - 10)
    local n = #m.lines + 1
    local top = math.max(6, math.min(self.height - n * step - 6, m.y - n * step / 2))
    for i = 0, n - 1 do
        local ty = top + i * step
        local c = i == 0 and { 1, 1, 1 } or m.colour
        self:drawLine(nil, m.x, m.y, right and edge - 4 or edge + 4, ty + step / 2 - 2, 1, 0.5, c[1], c[2], c[3])
        local text = i == 0 and m.title or m.lines[i]
        local tw = tm:MeasureStringX(self.font, text)
        local tx = right and edge or edge - tw
        self:drawRect(tx - 3, ty - 1, tw + 6, step - 2, pinned and 0.85 or 0.7, 0.05, 0.06, 0.07)
        self:drawText(text, tx, ty, c[1], c[2], c[3], 1, self.font)
    end
end

function RVFBodyFigure:drawLayerButtons()
    local fh = getTextManager():getFontHeight(self.font)
    local tm = getTextManager()
    self.layerHits = {}
    local labels, total = {}, 0
    for _, l in ipairs(LAYERS) do
        local t = getText("UI_rvfbody_layer_" .. l)
        labels[l] = t
        total = total + tm:MeasureStringX(self.font, t) + 22
    end
    local bar = self:barHeight()
    local y = self.height - bar + (bar - fh) / 2
    self:drawRect(0, self.height - bar, self.width, bar, 0.85, 0.04, 0.045, 0.05)
    local x = (self.width - total) / 2
    for _, l in ipairs(LAYERS) do
        local on = self.layer == l
        local c = on and 1 or 0.55
        local w = tm:MeasureStringX(self.font, labels[l]) + 22
        self:drawRect(x + 2, y + fh / 2 - 3, 6, 6, 1, c, c * 0.8, c * 0.6)
        self:drawText(labels[l], x + 12, y, c, c, c, 1, self.font)
        table.insert(self.layerHits, { x = x, w = w, id = l })
        x = x + w
    end
end

function RVFBodyFigure:markerAt(x, y)
    local best, bd = nil, 22 * 22
    for _, m in ipairs(self.markers) do
        local d = (m.x - x) ^ 2 + (m.y - y) ^ 2
        if d < bd then best, bd = m, d end
    end
    return best
end

function RVFBodyFigure:onMouseWheel(del)
    local cx, cy, ppu = self:view()
    local mx, my = self:getMouseX() - cx, self:getMouseY() - cy
    local u, v = mx / ppu - self.panX, -my / ppu - self.panY
    self.zoom = math.max(1, math.min(4, self.zoom * (del < 0 and 1.15 or 1 / 1.15)))
    if self.zoom == 1 then
        self.panX, self.panY = 0, 0
    else
        local _, _, ppu2 = self:view()
        self.panX, self.panY = mx / ppu2 - u, -my / ppu2 - v
    end
    return true
end

function RVFBodyFigure:onMouseDown(x, y)
    self.drag = { x = x, y = y, px = self.panX, py = self.panY, moved = false }
    return true
end

function RVFBodyFigure:onMouseMove(dx, dy)
    local x, y = self:getMouseX(), self:getMouseY()
    if self.drag and isMouseButtonDown(0) then
        if math.abs(x - self.drag.x) + math.abs(y - self.drag.y) > 4 then self.drag.moved = true end
        if self.drag.moved and self.zoom > 1 then
            local _, _, ppu = self:view()
            self.panX = self.drag.px + (x - self.drag.x) / ppu
            self.panY = self.drag.py - (y - self.drag.y) / ppu
        end
    end
    self.hover = self:markerAt(x, y)
end

function RVFBodyFigure:onMouseMoveOutside()
    self.hover = nil
    if not isMouseButtonDown(0) then self.drag = nil end
end

function RVFBodyFigure:onMouseUp(x, y)
    local drag = self.drag
    self.drag = nil
    if drag and drag.moved then return true end
    local now = getTimestampMs()
    if self.lastClick and now - self.lastClick < 350 then
        self.zoom, self.panX, self.panY, self.lastClick = 1, 0, 0, nil
        return true
    end
    self.lastClick = now
    for _, h in ipairs(self.layerHits or {}) do
        if y >= self.height - self:barHeight() and x >= h.x and x <= h.x + h.w then
            self.layer = h.id
            self.pinned = nil
            return true
        end
    end
    local m = self:markerAt(x, y)
    if m and self.pinned ~= m.title then
        self.pinned = m.title
    else
        self.pinned = nil
    end
    return true
end
