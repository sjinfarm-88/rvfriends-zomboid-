require "Vehicles/ISUI/ISVehicleMenu"
require "Vehicles/TimedActions/ISAttachTrailerToVehicle"
require "Vehicles/TimedActions/ISDetachTrailerFromVehicle"
require "RVFRoadworthy_Client"
require "RVFRoadworthy_Reader"
require "RVFRoadworthy_Flash"

local R = RVFRoadworthy
local Jobs, State = R.Jobs, R.State
local Menu = {}
R.Menu = Menu

local SERVICE_ICON = "media/ui/vehicles/vehicle_repair.png"
local STATES = { soon = "IGUI_RVFRoadworthy_Soon", due = "IGUI_RVFRoadworthy_Due", overdue = "IGUI_RVFRoadworthy_Overdue" }

function Menu.jobName(id)
    return getText("IGUI_RVFRoadworthy_Job_" .. R.wordsFor(id))
end

local function label(snap, id)
    local word = State.word(snap.used[id])
    if not word or R.SERVICES[id].faulty then return Menu.jobName(id) end
    return Menu.jobName(id) .. " (" .. getText(STATES[word]) .. ")"
end

local function minutesLeft(player, snap, id)
    local hours = Jobs.hours(id, Jobs.level(player, id)) * (1 - (snap.work and snap.work[id] or 0))
    return math.max(1, math.floor(hours * 60 + 0.5))
end

function Menu.skillName(id)
    return Perks[R.SERVICES[id].skill]:getName()
end

function Menu.manualName(manual)
    return getText("IGUI_RVFRoadworthy_Manual_" .. manual)
end

local function why(player, id, kind, vehicle)
    if player:getVehicle() then return getText("IGUI_RVFRoadworthy_GetOut") end
    if Jobs.unskilled(player, id) then
        return getText("IGUI_RVFRoadworthy_Skill", Menu.skillName(id), tostring(R.SERVICES[id].level))
    end
    if Jobs.untaught(player, id, kind) then
        return getText("IGUI_RVFRoadworthy_ReadFirst", Menu.manualName(Jobs.manual(id, kind)), Menu.skillName(id), tostring(R.FROM_MEMORY))
    end
    if R.SERVICES[id].cord and R.Winter and not R.Winter.nearPower(vehicle) then return getText("IGUI_RVFRoadworthy_NoOutlet") end
    local hoist = Jobs.hoistMissing(vehicle, id)
    if hoist then return getText("IGUI_RVFRoadworthy_" .. hoist) end
    if Jobs.tooWet(id) then return getText("IGUI_RVFRoadworthy_TooWet") end
    local names = {}
    for _, item in ipairs(Jobs.missing(player, id, kind)) do names[#names + 1] = getItemNameFromFullType(item) end
    if #names > 0 then return getText("IGUI_RVFRoadworthy_Need", table.concat(names, ", ")) end
    return nil
end

function Menu.start(player, vehicle, id)
    local snap = R.Client.of(vehicle)
    if not snap or why(player, id, snap.kind, vehicle) then return end
    ISTimedActionQueue.clear(player)
    if not (TRVEngine_isInsideCabin and TRVEngine_isInsideCabin(player, vehicle)) then
        ISTimedActionQueue.add(ISPathFindAction:pathToVehicleAdjacent(player, vehicle))
    end
    ISTimedActionQueue.add(RVFRoadworthyJob:new(player, vehicle, id, snap.work and snap.work[id] or 0))
end

-- The work this vehicle can have done. Empty until the server has answered
function Menu.jobs(vehicle, player, place)
    local snap = R.Client.of(vehicle)
    R.Client.ask(player, vehicle)
    local list = {}
    if not snap then return list end
    for _, id in ipairs(R.SERVICE_ORDER) do
        local service = R.SERVICES[id]
        if snap.used[id] and (not place or service.place == place) then
            local reason = why(player, id, snap.kind, vehicle)
            list[#list + 1] = {
                danger = service.danger, id = id, label = label(snap, id), icon = R.own(service, snap.kind, "icon"), enabled = reason == nil, why = reason,
                minutes = minutesLeft(player, snap, id), run = function() Menu.start(player, vehicle, id) end,
            }
        end
    end
    return list
end

local PLACES = { steerbay = "tanks", roof = "roof", waste = "waste", waterinlet = "freshTank", roofunit = "units", batteries = "batteries",
    slides = "slides", compressor = "compressor", engine = "engine", fuel = "fuel", cooling = "cooling", intake = "intake",
    gearbox = "gearbox" }

-- For the coach: the work that belongs to one of its doors, wheels or bays
function R.placeActions(vehicle, place, player)
    local ours = PLACES[place] or (string.find(place, "^wheel") and "wheel")
    return ours and Menu.jobs(vehicle, player, ours) or {}
end

local function told(entry)
    return entry.why or getText("IGUI_RVFRoadworthy_Takes", tostring(entry.minutes))
end

local function addToContext(player, context, vehicle)
    local jobs = Menu.jobs(vehicle, player)
    if #jobs == 0 then return end
    local option = context:addOption(getText("IGUI_RVFRoadworthy_Service"), nil, nil)
    option.iconTexture = getTexture(SERVICE_ICON)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(option, sub)
    sub:addOption(getText("IGUI_RVFRoadworthy_OpenSheet"), player, Menu.showSheet, vehicle).iconTexture = getTexture(SERVICE_ICON)
    for _, entry in ipairs(jobs) do
        local line = sub:addOption(entry.label, nil, entry.run)
        line.iconTexture = getTexture(entry.icon)
        line.notAvailable = not entry.enabled
        local tip = ISWorldObjectContextMenu.addToolTip()
        tip.description = (entry.danger and "<RGB:1,0.3,0.25>" .. getText("IGUI_RVFRoadworthy_Danger") .. " <LINE> <RGB:1,1,1>" or "") .. told(entry)
        line.toolTip = tip
    end
end

local function open(menu, index)
    menu:setX(getPlayerScreenLeft(index) + getPlayerScreenWidth(index) / 2 - menu:getWidth() / 2)
    menu:setY(getPlayerScreenTop(index) + getPlayerScreenHeight(index) / 2 - menu:getHeight() / 2)
    menu:addToUIManager()
    if JoypadState.players[index + 1] then
        menu:setHideWhenButtonReleased(Joypad.DPadUp)
        setJoypadFocus(index, menu)
    end
end

function Menu.showRing(player, vehicle)
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    menu:clear()
    for _, entry in ipairs(Menu.jobs(vehicle, player)) do
        menu:addSlice(entry.label .. "\n" .. told(entry), getTexture(entry.icon), entry.enabled and entry.run or nil)
    end
    open(menu, player:getPlayerNum())
end

function Menu.showSheet(player, vehicle)
    if JoypadState.players[player:getPlayerNum() + 1] then return Menu.showRing(player, vehicle) end
    R.Sheet.show(player, vehicle)
end

function Menu.togglePark(player, vehicle)
    local snap = R.Client.of(vehicle)
    if snap then R.Client.send(player, snap.parked and "release" or "park", vehicle) end
end

local function addParkSlice(menu, player, vehicle)
    local snap = R.Client.of(vehicle)
    if not snap or snap.parked == nil or R.KINDS[snap.kind].brakes ~= "spring" or not vehicle:isDriver(player) then return end
    local key = snap.parked and "IGUI_RVFRoadworthy_Release" or "IGUI_RVFRoadworthy_Park"
    menu:addSlice(getText(key), getTexture("Item_CarBrakes"), Menu.togglePark, player, vehicle)
end

-- Computer engines tell the driver what is wrong: through the reader, or by counting the lamp's flashes
local function addCodeSlices(menu, player, vehicle)
    local snap = R.Client.of(vehicle)
    if not snap or not snap.computer or not vehicle:isDriver(player) then return end
    if not R.KINDS[snap.kind].petrol and R.Codes.hasReader(player, vehicle) then
        menu:addSlice(getText("IGUI_RVFRoadworthy_ReadCodes"), getTexture("Item_RVFRoadworthy_CodeReader"), R.Reader.show, player, vehicle)
    end
    if R.DashRead.powered(vehicle) then
        menu:addSlice(getText("IGUI_RVFRoadworthy_CountFlashes"), getTexture("media/ui/RVFRoadworthy/rvfr_dash_icon_check.png"), R.Flash.start, player, vehicle)
    end
end

local function addSeatSlices(menu, player, vehicle)
    addParkSlice(menu, player, vehicle)
    addCodeSlices(menu, player, vehicle)
end

local function wrap(name, vehicleOf, add)
    local before = ISVehicleMenu[name]
    ISVehicleMenu[name] = function(player, ...)
        local menu = getPlayerRadialMenu(player:getPlayerNum())
        local wasOpen = menu:isReallyVisible()
        before(player, ...)
        local vehicle = not wasOpen and vehicleOf(player)
        if vehicle and R.kindOf(vehicle) then add(menu, player, vehicle) end
    end
end

local fillOutside = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(index, context, vehicle, test)
    local result = fillOutside(index, context, vehicle, test)
    if not test and R.kindOf(vehicle) then addToContext(getSpecificPlayer(index), context, vehicle) end
    return result
end

-- Cranking the landing legs is most of the work of coupling a semi trailer, and dry ones crank four times as slowly
local function crank(action, trailer)
    local snap = trailer and R.kindOf(trailer) and R.Client.of(trailer)
    local late = snap and snap.used.legs and math.max(0, math.min(1, snap.used.legs - 1)) or 0
    if action.maxTime > 1 then action.maxTime = action.maxTime * (1 + 3 * late) end
    return action
end

local attach, detach = ISAttachTrailerToVehicle.new, ISDetachTrailerFromVehicle.new
function ISAttachTrailerToVehicle:new(character, tower, trailer, ...)
    return crank(attach(self, character, tower, trailer, ...), trailer)
end
function ISDetachTrailerFromVehicle:new(character, vehicle, ...)
    return crank(detach(self, character, vehicle, ...), vehicle:getVehicleTowing() or vehicle)
end

wrap("showRadialMenu", function(player) return player:getVehicle() end, addSeatSlices)
wrap("showRadialMenuOutside", function(player) return not player:getVehicle() and ISVehicleMenu.getVehicleToInteractWith(player) end,
    function(menu, player, vehicle)
        if #Menu.jobs(vehicle, player) == 0 then return end
        menu:addSlice(getText("IGUI_RVFRoadworthy_Service"), getTexture(SERVICE_ICON), Menu.showSheet, player, vehicle)
    end)
