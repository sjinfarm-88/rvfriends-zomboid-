require "ISUI/ISUI3DModel"
require "RVFCreator/Core"

local C = RVFCreator
local Live = {}
C.Live = Live

local LIVE_MAX = 64
local LIVE_MIN_HEIGHT = 8
local LIVE_PER_FRAME = 3
local LOADING_MS, LOADED_MS, LOADING_TRIES = 400, 600, 25
-- Zoom 25 is a point; y is minus the height, on a 1.0 tall person, that sits in the middle
local ZOOM_POINT, UNITS_PER_BODY = 25, 45.25
local LIVE_CAMERA = {
    hair = { zoom = 18.9, y = -0.895 },
    beard = { zoom = 20.6, y = -0.875 },
    people = { zoom = 19.6, y = -0.89 },
    try = { zoom = 21.4, y = -0.887 },
    face = { zoom = 22.7, y = -0.893 },
    outfit = { zoom = 0.5, y = -0.5 },
}

function Live.addTo(window)
    for name, method in pairs(Live) do
        if name ~= "addTo" then window[name] = method end
    end
end

function Live:liveTile(live, x, y, w, h)
    local lx, ly, lw, lh = self:listArea()
    if x < lx or x + w > lx + lw then return false end
    local top, bottom = math.max(y, ly), math.min(y + h, ly + lh)
    if bottom - top < LIVE_MIN_HEIGHT then return false end
    table.insert(self.liveSeen, { live = live, x = x, y = y, w = w, h = h, top = top, bottom = bottom })
    return true
end

-- The game doesn't clip a 3D view to the list, so a half scrolled tile gets a lower view of just the part that shows
function Live.liveFrame(camera, e)
    local shown, reach = e.bottom - e.top, ZOOM_POINT - camera.zoom
    local below = (e.top + e.bottom) / 2 - (e.y + e.h / 2)
    return ZOOM_POINT - reach * shown / e.h, camera.y + below * 2 * reach / e.h / UNITS_PER_BODY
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

function Live:staleLive()
    for _, m in ipairs(self.livePool or {}) do m.stale = true end
end

-- A tile whose body is still loading is dressed again until it's there, and once more for the versions of it that load after it
local function dressAgain(screen, m)
    local now = getTimestampMs()
    if screen.bodyLoading and screen:bodyLoading() then
        m.tries = (m.tries or 0) + 1
        m.again = m.tries <= LOADING_TRIES and now + LOADING_MS or nil
    else
        m.again = m.tries and now + LOADED_MS or nil
        m.tries = nil
    end
end

function Live:dressLive(m, live)
    m.again = nil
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
            dressAgain(self, m)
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
        dressAgain(self, m)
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
    local budget, now = LIVE_PER_FRAME, getTimestampMs()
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
        elseif m and (m.stale or m.again and now >= m.again) and budget > 0 then
            self:dressLive(m, e.live)
            budget = budget - 1
        end
        if m and m.liveKey == e.key then
            local zoom, yOffset = Live.liveFrame(LIVE_CAMERA[e.live.kind] or LIVE_CAMERA.try, e)
            m:setZoom(zoom)
            m:setYOffset(yOffset)
            m:setX(e.x)
            m:setY(e.top)
            m:setWidth(e.w)
            m:setHeight(e.bottom - e.top)
            m:setVisible(true)
        end
    end
end

return Live
