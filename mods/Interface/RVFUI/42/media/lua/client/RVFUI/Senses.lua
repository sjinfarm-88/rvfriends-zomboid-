require "RVFUI/Core"
require "RVFUI/ALife"

local UI = RVFUI
if UI.Senses then return end

local Senses = {}
UI.Senses = Senses

local DAY_ARC = 144
local MIN_ARC = 18
local HALF_FOV = math.rad(56)
local BODY = 0.4
local EDGE = math.rad(10)

function Senses.view3D()
    if RVFUI_viewValue then
        local on = RVFUI_viewValue("enabled")
        if on ~= nil then return on == 1 end
    end
    return UI.viewpointView() == true
end

function Senses.arcCos(nominal)
    if not nominal or nominal < MIN_ARC then nominal = DAY_ARC end
    return math.max(-1, (180 - nominal) / 180)
end

function Senses.lookYaw(player)
    local yaw = Senses.view3D() and RVFUI_cameraYaw and RVFUI_cameraYaw()
    return yaw or player:getDirectionAngleRadians()
end

function Senses.frame(player)
    local yaw = Senses.lookYaw(player)
    return {
        pn = player:getPlayerNum(), x = player:getX(), y = player:getY(), z = player:getZ(),
        fx = math.cos(yaw), fy = math.sin(yaw),
        arc = Senses.arcCos(RVFUI_visionArc and RVFUI_visionArc()),
        hear = player:getDetectionRange(),
        fair = Senses.view3D(),
    }
end

function Senses.within(frame, dx, dy)
    if not frame.fair then return true end
    local dist = math.sqrt(dx * dx + dy * dy)
    return dist < frame.hear or dx * frame.fx + dy * frame.fy >= dist * frame.arc
end

function Senses.zombies(player, list, range)
    local out = {}
    if not list then return out end
    local frame = Senses.frame(player)
    if RVFUI_zombiesSensed then return Senses.places(RVFUI_zombiesSensed(list, frame, range), frame) end
    local r2 = range * range
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z then
            local zx, zy = z:getX(), z:getY()
            local dx, dy = zx - frame.x, zy - frame.y
            local d2 = dx * dx + dy * dy
            if d2 <= r2 and math.abs(z:getZ() - frame.z) < 1 and not z:isDead() and z:getTargetAlpha(frame.pn) > 0
                    and Senses.within(frame, dx, dy) and not UI.ALife.isPerson(z) then
                out[#out + 1] = { x = zx, y = zy, dist = math.sqrt(d2) }
            end
        end
    end
    return out
end

function Senses.places(zombies, from)
    local out = {}
    for i = 0, zombies:size() - 1 do
        local z = zombies:get(i)
        if not UI.ALife.isPerson(z) then
            local x, y = z:getX(), z:getY()
            local dx, dy = x - from.x, y - from.y
            out[#out + 1] = { x = x, y = y, dist = math.sqrt(dx * dx + dy * dy) }
        end
    end
    return out
end

function Senses.camera(player)
    local yaw = Senses.lookYaw(player)
    local x, y, half = player:getX(), player:getY(), HALF_FOV
    if RVFUI_viewValue and Senses.view3D() then
        x = x + (RVFUI_viewValue("cameraX") or 0)
        y = y + (RVFUI_viewValue("cameraY") or 0)
        local fovY = RVFUI_viewValue("frameFovY")
        if fovY and fovY > 0.1 and fovY < 3 then
            local core = getCore()
            half = math.atan(math.tan(fovY / 2) * core:getScreenWidth() / math.max(1, core:getScreenHeight()))
        end
    end
    return { x = x, y = y, fx = math.cos(yaw), fy = math.sin(yaw), half = half }
end

function Senses.bearing(cam, x, y)
    local dx, dy = x - cam.x, y - cam.y
    return math.atan2(dy * cam.fx - dx * cam.fy, dx * cam.fx + dy * cam.fy)
end

function Senses.onScreen(cam, x, y)
    local dx, dy = x - cam.x, y - cam.y
    local dist = math.sqrt(dx * dx + dy * dy)
    local body = math.min(EDGE, math.atan2(BODY, math.max(dist, 0.01)))
    return math.abs(Senses.bearing(cam, x, y)) <= cam.half + body
end

return Senses
