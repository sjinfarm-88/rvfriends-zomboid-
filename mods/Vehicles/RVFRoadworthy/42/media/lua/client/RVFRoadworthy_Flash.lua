require "RVFRoadworthy/Codes"
require "RVFRoadworthy_DashRead"

-- Without a reader: the engine lamp counts its codes out, red for those still there and amber for old ones
local R = RVFRoadworthy
local Flash = {}
R.Flash = Flash

local ON_MS, OFF_MS = 280, 300
local BETWEEN_DIGITS_MS, BETWEEN_CODES_MS = 1000, 2200
local NO_CODES, NO_CAR_CODES = 25, 12

local showing

local function add(plan, code, from)
    local at, flash = from, code.flash
    for _, digit in ipairs({ math.floor(flash / 10), flash % 10 }) do
        for _ = 1, digit do
            plan[#plan + 1] = { from = at, till = at + ON_MS, active = code.active }
            at = at + ON_MS + OFF_MS
        end
        at = at + BETWEEN_DIGITS_MS
    end
    return at
end

function Flash.plan(codes, nothing)
    local plan, says, at = {}, {}, 0
    for _, code in ipairs(codes) do
        if code.flash then
            at = add(plan, code, at)
            says[#says + 1] = { at = at, code = code }
            at = at + BETWEEN_CODES_MS
        end
    end
    if #says == 0 then
        at = add(plan, { flash = nothing }, at)
        says[1] = { at = at, nothing = nothing }
    end
    return plan, says, says[#says].at
end

function Flash.start(player, vehicle)
    local snap = R.Client.of(vehicle)
    if not snap then return end
    local plan, says, long = Flash.plan(snap.codes, R.KINDS[snap.kind].petrol and NO_CAR_CODES or NO_CODES)
    showing = { player = player, vehicle = vehicle, kind = snap.kind, plan = plan, says = says, long = long, from = getTimestampMs(), told = 0 }
end

function Flash.isOn(vehicle)
    return showing ~= nil and showing.vehicle == vehicle
end

-- nil in the dark, otherwise "active" or "stored"
function Flash.lamp(vehicle, ms)
    if not Flash.isOn(vehicle) then return nil end
    local at = ms - showing.from
    for _, one in ipairs(showing.plan) do
        if at >= one.from and at < one.till then return one.active and "active" or "stored" end
    end
    return nil
end

local function tell(said)
    local text, code = nil, said.code
    if not code then
        text = getText("IGUI_RVFRoadworthy_Flash_none", tostring(said.nothing))
    elseif R.Codes.understands(showing.player, showing.kind) then
        text = getText("IGUI_RVFRoadworthy_Flash_code", tostring(code.flash), code.text)
    else
        text = getText("IGUI_RVFRoadworthy_Flash_number", tostring(code.flash))
    end
    HaloTextHelper.addText(showing.player, text)
end

function Flash.tick()
    if not showing then return end
    if not showing.vehicle:isDriver(showing.player) or not R.DashRead.powered(showing.vehicle) then
        showing = nil
        return
    end
    local at = getTimestampMs() - showing.from
    local next = showing.says[showing.told + 1]
    if next and at >= next.at then
        showing.told = showing.told + 1
        tell(next)
    end
    if at > showing.long + BETWEEN_DIGITS_MS then showing = nil end
end

Events.OnTick.Add(Flash.tick)
