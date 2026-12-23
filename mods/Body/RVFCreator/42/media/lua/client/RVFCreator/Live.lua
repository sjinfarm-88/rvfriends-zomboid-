require "ISUI/ISUI3DModel"
require "RVFCreator/Core"

local C = RVFCreator
local Live = {}
C.Live = Live

local LIVE_MAX = 30
local LIVE_PER_FRAME = 3
-- Zoom 25 is a point; y is minus the height, on a 1.0 tall person, that sits in the middle
local LIVE_CAMERA = {
    hair = { zoom = 18.9, y = -0.895 },
    beard = { zoom = 20.6, y = -0.875 },
    people = { zoom = 19.6, y = -0.89 },
    try = { zoom = 21.4, y = -0.887 },
    outfit = { zoom = 0.5, y = -0.03 },
}

function Live.addTo(window)
    for name, method in pairs(Live) do
        if name ~= "addTo" then window[name] = method end
    end
end

function Live:liveTile(live, x, y, w, h)
    local lx, ly, lw, lh = self:listArea()
    if y < ly or y + h > ly + lh or x < lx or x + w > lx + lw then return false end
    table.insert(self.liveSeen, { live = live, x = x, y = y, w = w, h = h })
    return true
end

function Live:newLiveModel()
    local screen = self
    local m = ISUI3DModel:new(0, 0, 10, 10)
    self:addChild(m)
    m:setState("idle")
    m:setDirection(IsoDirections.S)
    m:setIsometric(false)
    m:setDoRandomExtAnimations(false)
    m:setSurvivorDesc(self:liveSurvivor())
    m.onMouseDown = function() return screen:onMouseDown(screen:getMouseX(), screen:getMouseY()) end
    m.onRightMouseDown = function() return screen.onRightMouseDown and screen:onRightMouseDown(screen:getMouseX(), screen:getMouseY()) end
    m.onMouseWheel = function(_, del) return screen:onMouseWheel(del) end
    m:setVisible(false)
    return m
end

function Live:dressLive(m, live)
    local camera = LIVE_CAMERA[live.kind] or LIVE_CAMERA.try
    m:setZoom(camera.zoom)
    m:setYOffset(camera.y)
    local ok, putBack = pcall(function() return live.kind ~= "outfit" and self.bareHead and self:bareHead() or nil end)
    self:dressLiveAs(m, live)
    if ok and putBack then putBack() end
    if not ok then C.log("bare head failed: " .. tostring(putBack)) end
end

function Live:dressLiveAs(m, live)
    if live.apply then
        local undo
        local ok, err = pcall(function()
            undo = live.apply()
            m:setSurvivorDesc(self:liveSurvivor())
        end)
        if undo then undo() end
        if not ok then C.log("preview tile failed: " .. tostring(err)) end
        m.stale = false
        return
    end
    local hv = self:liveSurvivor():getHumanVisual()
    local hair, beard = hv:getHairModel(), hv:getBeardModel()
    local ok, err = pcall(function()
        if live.kind == "beard" then hv:setBeardModel(live.id) else hv:setHairModel(live.id) end
        if self.fitHead then self:fitHead() end
        m:setSurvivorDesc(self:liveSurvivor())
    end)
    hv:setHairModel(hair)
    hv:setBeardModel(beard)
    if self.fitHead then self:fitHead() end
    if not ok then C.log("style tile failed: " .. tostring(err)) end
    m.stale = false
end

function Live:hideLive()
    for _, m in ipairs(self.livePool or {}) do
        m.liveKey = nil
        m:setVisible(false)
    end
end

function Live:placeLive()
    self.livePool = self.livePool or {}
    local wanted, byKey, seen = {}, {}, {}
    for _, e in ipairs(self.liveSeen or {}) do
        if #wanted >= LIVE_MAX then break end
        local base = e.live.kind .. ":" .. e.live.id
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
                self:dressLive(m, e.live)
                m.liveKey = e.key
                budget = budget - 1
            end
        elseif m and m.stale and budget > 0 then
            self:dressLive(m, e.live)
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

return Live
