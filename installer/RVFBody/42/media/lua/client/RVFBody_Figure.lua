require "ISUI/ISPanel"
require "RVFBody/Content"

local B = RVFBody
local FS = UIFont.Small

local TEX = {}
local function tex(name)
    if TEX[name] == nil then TEX[name] = getTexture("media/ui/RVFBody/" .. name .. ".png") or false end
    return TEX[name] or nil
end

local PART_AT = {
    Head = { 0.500, 0.061 }, Neck = { 0.500, 0.156 }, Torso_Upper = { 0.500, 0.264 }, Torso_Lower = { 0.500, 0.391 },
    Groin = { 0.500, 0.479 }, UpperArm_L = { 0.733, 0.269 }, ForeArm_L = { 0.814, 0.372 }, Hand_L = { 0.847, 0.435 },
    UpperLeg_L = { 0.655, 0.602 }, LowerLeg_L = { 0.718, 0.831 }, Foot_L = { 0.754, 0.977 }, UpperArm_R = { 0.267, 0.269 },
    ForeArm_R = { 0.186, 0.372 }, Hand_R = { 0.153, 0.435 }, UpperLeg_R = { 0.345, 0.602 }, LowerLeg_R = { 0.282, 0.831 },
    Foot_R = { 0.246, 0.977 },
}
local SLOT_AT = {
    brain = { 0.500, 0.058 }, eyes = { 0.500, 0.082 }, ears = { 0.560, 0.088 }, heart = { 0.504, 0.300 },
    lungs = { 0.422, 0.272 }, liver = { 0.453, 0.348 }, stomach = { 0.559, 0.352 }, kidneys = { 0.441, 0.372 },
    spine = { 0.500, 0.320 }, skin = { 0.600, 0.410 }, skeleton = { 0.380, 0.300 }, blood = { 0.470, 0.240 },
    power = { 0.530, 0.425 },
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

function RVFBodyFigure:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.layer = "auto"
    o.zoom, o.panX, o.panY = 1, 0, 0
    o.backgroundColor = { r = 0.05, g = 0.055, b = 0.06, a = 0.95 }
    o.borderColor = { r = 0.3, g = 0.35, b = 0.34, a = 0.6 }
    o.markers = {}
    return o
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

local BAR = 26

function RVFBodyFigure:imageRect()
    local avail = self.height - 12 - BAR
    local h = avail * self.zoom
    local w = h / 2
    return (self.width - w) / 2 + self.panX, 6 + (avail - h) / 2 + self.panY, w, h
end

function RVFBodyFigure:drawLayer(name, alpha, ix, iy, iw, ih)
    local t = tex(name)
    if t then self:drawTextureScaled(t, ix, iy, iw, ih, alpha, 1, 1, 1) end
end

function RVFBodyFigure:render()
    self:setStencilRect(0, 0, self.width, self.height)
    local rec = B.Client.get(self.player) or B.newRecord()
    local ix, iy, iw, ih = self:imageRect()
    local inner = self.layer == "bones" or self.layer == "organs"
    self:drawLayer("Skin", inner and 0.3 or 1, ix, iy, iw, ih)
    if self.layer == "bones" then self:drawLayer("Bones", 1, ix, iy, iw, ih) end
    if self.layer == "organs" then self:drawLayer("Organs", 1, ix, iy, iw, ih) end
    self.markers = {}
    local glow = tex("Glow")
    local pulse = 0.65 + 0.35 * math.sin(getTimestampMs() / 220)
    for _, m in ipairs(self:collect(rec, B.tocLimbs(self.player))) do
        if m.layers[self.layer] then
            local mx, my = ix + m.at[1] * iw, iy + m.at[2] * ih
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
    local fh = getTextManager():getFontHeight(FS)
    local right = m.x < self.width / 2
    local lx = right and math.min(self.width - 150, m.x + 60) or math.max(10, m.x - 200)
    local n = #m.lines + 1
    local top = math.max(6, math.min(self.height - n * (fh + 4) - 6, m.y - n * (fh + 4) / 2))
    for i = 0, n - 1 do
        local ty = top + i * (fh + 4)
        local ex = right and lx - 4 or lx + 194
        local c = i == 0 and { 1, 1, 1 } or m.colour
        self:drawLine2(m.x, m.y, ex, ty + fh / 2, 0.5, c[1], c[2], c[3])
        local text = i == 0 and m.title or m.lines[i]
        local tw = getTextManager():MeasureStringX(FS, text)
        local tx = right and lx or lx + 190 - tw
        self:drawRect(tx - 3, ty - 1, tw + 6, fh + 2, pinned and 0.85 or 0.7, 0.05, 0.06, 0.07)
        self:drawText(text, tx, ty, c[1], c[2], c[3], 1, FS)
    end
end

function RVFBodyFigure:drawLayerButtons()
    local fh = getTextManager():getFontHeight(FS)
    local tm = getTextManager()
    self.layerHits = {}
    local labels, total = {}, 0
    for _, l in ipairs(LAYERS) do
        local t = getText("UI_rvfbody_layer_" .. l)
        labels[l] = t
        total = total + tm:MeasureStringX(FS, t) + 22
    end
    local y = self.height - BAR + (BAR - fh) / 2
    self:drawRect(0, self.height - BAR, self.width, BAR, 0.85, 0.04, 0.045, 0.05)
    local x = (self.width - total) / 2
    for _, l in ipairs(LAYERS) do
        local on = self.layer == l
        local c = on and 1 or 0.55
        local w = tm:MeasureStringX(FS, labels[l]) + 22
        self:drawRect(x + 2, y + fh / 2 - 3, 6, 6, 1, c, c * 0.8, c * 0.6)
        self:drawText(labels[l], x + 12, y, c, c, c, 1, FS)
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
    local old = self.zoom
    self.zoom = math.max(1, math.min(3, self.zoom * (del < 0 and 1.15 or 1 / 1.15)))
    local mx, my = self:getMouseX() - self.width / 2, self:getMouseY() - self.height / 2
    local k = self.zoom / old
    self.panX = mx - (mx - self.panX) * k
    self.panY = my - (my - self.panY) * k
    if self.zoom == 1 then self.panX, self.panY = 0, 0 end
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
            self.panX, self.panY = self.drag.px + x - self.drag.x, self.drag.py + y - self.drag.y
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
        if y >= self.height - BAR and x >= h.x and x <= h.x + h.w then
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
