require "RVFRoadworthy_Menu"

local R = RVFRW
local Jobs, State, Menu = R.Jobs, R.State, R.Menu
local Rig = {}
R.Rig = Rig

local MAX_LENGTH = 8

local function text(key, ...)
    return getText("IGUI_RVFRoadworthy_" .. key, ...)
end

local function grouped(number)
    local digits = tostring(math.floor(number + 0.5))
    local from = #digits % 3
    local parts = {}
    if from > 0 then parts[1] = string.sub(digits, 1, from) end
    for i = from + 1, #digits, 3 do parts[#parts + 1] = string.sub(digits, i, i + 2) end
    return table.concat(parts, ",")
end

Rig.grouped = grouped

function Rig.vehicles(vehicle)
    for _ = 1, MAX_LENGTH do
        local tower = vehicle:getVehicleTowedBy()
        if not tower then break end
        vehicle = tower
    end
    local list = {}
    for _ = 1, MAX_LENGTH do
        if R.kindOf(vehicle) then list[#list + 1] = vehicle end
        vehicle = vehicle:getVehicleTowing()
        if not vehicle then break end
    end
    return list
end

function Rig.name(vehicle)
    local script = vehicle:getScript()
    return getTextOrNull("IGUI_VehicleName" .. (script:getCarModelName() or script:getName())) or text("Kind_" .. R.kindOf(vehicle))
end

local function every(days)
    return days <= 1 and text("EveryDay") or text("EveryDays", grouped(days))
end

local function sinceDays(days)
    if days < 1 then return text("Today") end
    return days < 2 and text("Yesterday") or text("DaysAgo", grouped(math.floor(days)))
end

local function leak(snap)
    return (snap.leakFront or 0) + (snap.leakRear or 0)
end

local WEAR = { { 0.35, "WearLittle", 0.2 }, { 0.7, "WearHalf", 0.5 }, { 0.9, "WearThin", 0.8 }, { 100, "WearGone", 1 } }

local function judge(used, player)
    local level = player:getPerkLevel(Perks.Mechanics)
    if level >= R.JUDGES_WEAR.exactly then return text("Worn", tostring(math.floor(used * 100 + 0.5))), used end
    if level < R.JUDGES_WEAR.roughly and used < 1 then return text("WearUnknown", tostring(R.JUDGES_WEAR.roughly)), nil, "unknown" end
    for _, step in ipairs(WEAR) do
        if used < step[1] then return text(step[2]), step[3] end
    end
end

function Rig.used(id, worn, player)
    local part = R.Salvage.PARTS[id]
    if not worn then return text("UsedNoWear"), 0, "good" end
    if part.tested and R.Salvage.hasMeter(player) then
        local volts = R.Salvage.volts(id, worn)
        return text("Meter_" .. id, string.format("%.1f", volts)), worn, worn >= R.Parts.FAILS_FROM and "wornout" or worn >= 0.7 and "worn" or "good"
    end
    local said, seen, hidden = judge(worn, player)
    if not hidden and player:getPerkLevel(Perks.Mechanics) >= R.JUDGES_WEAR.exactly then
        local life = R.SERVICES[id].on.car.life
        said = text("MilesOf", grouped(worn * life), grouped(life))
    end
    return said, seen, hidden or worn >= R.Parts.FAILS_FROM and "wornout" or worn >= 0.7 and "worn" or "good"
end

local function note(snap, id, player)
    local service = R.SERVICES[id]
    if service.strip then return Rig.used(service.strip, snap.worn and snap.worn[service.strip], player) end
    if snap.gone and snap.gone[id] then return text("Missing_part") end
    if id == "airLines" then return text("Loses", grouped(math.max(1, leak(snap)))) end
    if id == "batteryTerminals" and snap.battery and snap.battery.years >= R.Gear.BATTERY.fresh then
        return text("OldBattery", tostring(math.floor(snap.battery.years)), tostring(math.floor(snap.battery.holds * 100 + 0.5)))
    end
    if id == "exhaustFluid" then return text("Note_exhaustFluid", tostring(math.floor(snap.def.level * 100 + 0.5))) end
    if service.offered or service.faulty then return text("Note_" .. R.wordsFor(id)) end
    if service.share then return text("Note_" .. id, tostring(math.floor(math.min(1, id == "waste" and (snap.waste or 0) / R.WASTE_TANK or snap.used[id]) * 100 + 0.5))) end
    if service.broken and snap.used[id] == R.OVERDUE then return text("Note_" .. id) end
    local plan = service.on[snap.kind]
    if plan.life then return judge(snap.used[id], player) end
    local since = snap.since[id] or { miles = 0, days = 0 }
    local byMiles = plan.miles and since.miles / plan.miles or -1
    if plan.days and since.days / plan.days > byMiles then return text("LastDone", sinceDays(since.days), every(plan.days)) end
    return text("MilesOf", grouped(since.miles), grouped(plan.miles))
end

local LEAKS = { airLines = true, coolantHose = true, radiator = true, radiatorSolder = true }

local function condition(snap, id)
    local service = R.SERVICES[id]
    if snap.gone and snap.gone[id] then return "missing", 100 end
    if service.faulty then return LEAKS[id] and "leaking" or "failed", 100 end
    if id == "uncage" then return "woundback", 1.1 end
    if service.offered and snap.used[id] < R.SOON then return "offered", -1 end
    return State.word(snap.used[id]) or "good", snap.used[id]
end

local function place(snap, id)
    if id ~= "airLines" then return R.SERVICES[id].place end
    return snap.leakFront and "leakFront" or "leakRear"
end

local BRAKES_HAVE_OWN_WORDS = { electric = { brakeAdjust = true, bearings = true }, assisted = { airLines = true } }

local function words(kind, id)
    if R.KINDS[kind].petrol and R.SERVICES[id].petrol then return id .. "_petrol" end
    local own = BRAKES_HAVE_OWN_WORDS[R.KINDS[kind].brakes]
    return own and own[id] and id .. "_" .. R.KINDS[kind].brakes or R.wordsFor(id)
end

function Rig.work(vehicles, player, strip)
    local list = {}
    for i, vehicle in ipairs(vehicles) do
        local snap = R.Client.of(vehicle)
        for _, job in ipairs(Menu.jobs(vehicle, player, nil, strip)) do
            local state, rank = condition(snap, job.id)
            local said, seen, hidden = note(snap, job.id, player)
            list[#list + 1] = {
                key = vehicle:getId() .. job.id, index = i, order = #list, vehicle = vehicle, snap = snap, id = job.id,
                job = job, name = Menu.jobName(job.id), owner = Rig.name(vehicle), note = said, seen = seen, state = hidden or state,
                rank = rank, place = place(snap, job.id), words = words(snap.kind, job.id),
            }
        end
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.order < b.order
    end)
    return list
end

function Rig.headline(vehicles)
    local names, lines = {}, {}
    for i, vehicle in ipairs(vehicles) do
        names[i] = Rig.name(vehicle)
        local snap = R.Client.of(vehicle)
        if snap and i == 1 then
            lines[1] = text("Miles", grouped(snap.miles))
            if snap.front then lines[2] = text("AirAt", tostring(math.min(snap.front, snap.rear))) end
            if snap.front and leak(snap) > 0 then lines[3] = text("Loses", grouped(math.max(1, leak(snap)))) end
        end
    end
    return table.concat(names, " + "), table.concat(lines, "   ")
end

function Rig.effect(entry)
    return text("Effect_" .. entry.words, grouped(math.max(1, leak(entry.snap))))
end

local function manual(entry)
    return Menu.manualName(Jobs.manual(entry.id, entry.snap.kind))
end

function Rig.steps(entry, player)
    local list = {}
    if Jobs.untaught(player, entry.id, entry.snap.kind) then return list, text("InTheManual", manual(entry)) end
    for i = 1, 4 do list[i] = getTextOrNull("IGUI_RVFRoadworthy_How_" .. entry.words .. "_" .. i) end
    return list
end

local function clock(minutes)
    local hours = math.floor(minutes / 60)
    local rest = math.floor(minutes - hours * 60)
    if hours == 0 then return rest > 1 and text("Minutes", tostring(rest)) or text("Minute") end
    if rest == 0 and hours == 1 then return text("Hour") end
    if rest == 0 then return text("Hours", tostring(hours)) end
    return text("HoursMinutes", tostring(hours), tostring(rest))
end

Rig.clock = clock

function Rig.time(entry)
    local real = entry.job.minutes * getGameTime():getMinutesPerDay() / 1440
    return clock(entry.job.minutes), text("ForYou", clock(math.max(1, math.floor(real + 0.5))))
end

function Rig.tools(entry)
    local list = {}
    for i, tool in ipairs(entry.job.tools or {}) do
        local script = tool.icon and getScriptManager():FindItem(tool.icon)
        list[i] = { name = text("Tool_" .. tool.id), saves = text("SavesMinutes", tostring(tool.minutes)),
            icon = script and script:getNormalTexture() or getTexture("media/ui/RVFRoadworthy/rvfr_shop.png") }
    end
    return list
end

function Rig.banked(entry)
    local part = entry.snap.work and entry.snap.work[entry.id] or 0
    return part >= 0.01 and text("PartDone", tostring(math.floor(part * 100))) or nil
end

function Rig.practice(entry, player)
    local service, lines = R.SERVICES[entry.id], {}
    local plan = service.on[entry.snap.kind]
    if plan and not plan.life and not service.share and Jobs.lasts(player) then lines[1] = text("Lasts", tostring(math.floor((Jobs.lasts(player) - 1) * 100 + 0.5))) end
    local fill = R.fillOf(service, entry.snap.kind)
    if fill and fill[2] > 1 and not service.exact and player:getPerkLevel(Perks.Maintenance) >= R.CAREFUL.thrifty then lines[#lines + 1] = text("Thrifty") end
    return #lines > 0 and table.concat(lines, " ") or nil
end

function Rig.needs(entry, player)
    local service, list = R.SERVICES[entry.id], Jobs.needs(entry.id, entry.snap.kind)
    local missing = {}
    for _, type in ipairs(Jobs.missing(player, entry.id, entry.snap.kind, entry.vehicle)) do missing[type] = true end
    for _, need in ipairs(list) do
        local script = getScriptManager():FindItem(need.type)
        need.name = getItemNameFromFullType(need.type) .. (need.count > 1 and not need.partly and " x" .. need.count or "")
        need.icon = script and script:getNormalTexture()
        need.have = not missing[need.type]
        local instead = need.have and not need.usedUp and player:getInventory():getItemCountRecurse(need.type) == 0 and R.Shop.instead(player, entry.vehicle, entry.id, need.type)
        if instead then need.said = text("Tool_" .. instead) end
        local part = need.usedUp and R.Salvage.partOf(need.type)
        if part and need.have then
            local _, worn = R.Salvage.best(player:getInventory(), need.type)
            if worn > 0 then need.said = Rig.used(part, worn, player) end
        end
    end
    if service.level then
        list[#list + 1] = { name = text("SkillLevel", Menu.skillName(entry.id), tostring(service.level)), have = not Jobs.unskilled(player, entry.id) }
    end
    if service.big and Jobs.level(player, entry.id) < R.FROM_MEMORY then
        local item = R.MANUAL_ITEMS[Jobs.manual(entry.id, entry.snap.kind)]
        list[#list + 1] = { name = manual(entry), read = true, icon = R.icon("Item_RVFRoadworthy_" .. item), have = not Jobs.untaught(player, entry.id, entry.snap.kind) }
    end
    return list
end

local WORN_IN = 0.1

function Rig.due(vehicle, snap, player)
    local list, good = {}, true
    local foresees = player ~= nil and player:getPerkLevel(Perks.Maintenance) >= R.CAREFUL.foresees
    for id, used in pairs(snap.used) do
        if R.SERVICES[id].secret then used = player and R.Sensors.seen(player) and used or 0 end
        local service, plan = R.SERVICES[id], R.SERVICES[id].on[snap.kind]
        local when
        used = service.faulty and used > 0 and 100 or service.offered and used < R.SOON and -1 or used
        if used >= 1 then
            when, good = text("Now"), false
        elseif plan and plan.life and foresees then
            when = text("AtMiles", grouped(math.floor((snap.miles + (1 - used) * plan.life) / 100 + 0.5) * 100))
        elseif plan and (plan.life or service.share) then
            when = used >= R.SOON and text("Soon")
        elseif plan then
            local since = snap.since[id] or { miles = 0, days = 0 }
            local byMiles, byDays = plan.miles and since.miles / plan.miles or -1, plan.days and since.days / plan.days or -1
            local function left(field)
                if used >= WORN_IN then return since[field] * (1 / used - 1) end
                return plan[field] * (since.lasts or 1) - since[field]
            end
            if byDays > byMiles or not plan.miles then
                local days = left("days")
                when = days < 1.5 and text("Tomorrow") or R.Log.short(R.Log.today() + math.floor(days))
            else
                when = text("AtMiles", grouped(snap.miles + left("miles")))
            end
        end
        if when and not service.instead then list[#list + 1] = { rank = used, id = id, words = text("Due_" .. id) .. ": " .. when } end
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.id < b.id
    end)
    for i, entry in ipairs(list) do list[i] = entry.words end
    return list, good
end

function Rig.near(vehicles, player, reach)
    for _, vehicle in ipairs(vehicles) do
        if vehicle:getSquare() and math.abs(vehicle:getX() - player:getX()) < reach and math.abs(vehicle:getY() - player:getY()) < reach then
            return true
        end
    end
    return false
end
