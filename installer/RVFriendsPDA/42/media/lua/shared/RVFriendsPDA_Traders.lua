local T = require 'PRPGE_TradersData'
local okP, Pool = pcall(require, 'PRPGE_TraderPool')
if not okP or type(Pool) ~= 'table' then Pool = nil end

RVFriendsPDA = RVFriendsPDA or {}
local R = RVFriendsPDA

-- Items from the mods on our lists. Only items this game has are added, at the end of each list:
-- a survivor's shop remembers its offers by their place in the list.
R.SELLS = {
    EN = {
        { item = 'Base.Jumpstarter', price = 45, stock = { 1, 1 }, tier = 2 },
        { item = 'Base.LongHose', price = 15, stock = { 1, 2 }, tier = 2 },
        { item = 'Base.AxleNormalTire2', price = 70, stock = { 1, 2 }, tier = 4 },
        { item = 'Base.DoubleNormalTire2', price = 80, stock = { 1, 2 }, tier = 4 },
    },
    SV = {
        { item = 'CampingChairsPrototype.RegularChairFolded', price = 15, stock = { 1, 1 }, tier = 1 },
        { item = 'NomadBedding.SleepingPad', price = 20, stock = { 1, 1 }, tier = 1 },
        { item = 'NomadBedding.DownQuiltOliveGray', price = 45, stock = { 1, 1 }, tier = 2 },
        { item = 'Base.NomadCampingLantern', price = 35, stock = { 1, 1 }, tier = 2 },
        { item = 'CampingStovePrototype.CampingStove', price = 50, stock = { 1, 1 }, tier = 3 },
        { item = 'LiveWater.WaterFilter', price = 60, stock = { 1, 1 }, tier = 3 },
        { item = 'Base.KRFBagHiking', price = 70, stock = { 1, 1 }, tier = 3 },
    },
    SC = {
        { item = 'LiveWire.VoltageTester', price = 20, stock = { 1, 1 }, tier = 2 },
        { item = 'LiveWire.CouplingKit', price = 25, stock = { 1, 2 }, tier = 2 },
        { item = 'LiveWire.SolarCell', price = 55, stock = { 1, 2 }, tier = 3 },
        { item = 'LiveWire.DeepCycleBattery', price = 110, stock = { 1, 1 }, tier = 4 },
        { item = 'Base.Mov_LiveWire_SolarPanel', price = 220, stock = { 1, 1 }, tier = 5 },
    },
    TC = {
        { item = 'Base.KRFBagDuffel', price = 45, stock = { 1, 1 }, tier = 2 },
    },
}

R.BUYS = {
    EN = { { item = 'Base.AxleOldTire2', price = 18, want = { 1, 2 } } },
    SC = { { item = 'LiveWire.SolarCell', price = 18, want = { 1, 2 } } },
}

R.MISSIONS = {
    EN = {
        { id = 'en_rvf_truck_tires', kind = 'deliver', item = 'Base.AxleOldTire2', n = { 1, 2 }, money = 0, rep = 1, xp = 0, minTier = 3 },
        { id = 'en_rvf_jumpstarter', kind = 'deliver', item = 'Base.Jumpstarter', n = { 1, 1 }, money = 0, rep = 1, xp = 0, minTier = 2 },
    },
    SV = {
        { id = 'sv_rvf_night_out', kind = 'survive', n = { 12, 24 }, money = 0, rep = 1, xp = 0, minTier = 2 },
    },
    SC = {
        { id = 'sc_rvf_solar', kind = 'deliver', item = 'LiveWire.SolarCell', n = { 1, 2 }, money = 0, rep = 1, xp = 0, minTier = 3 },
    },
}

local function exists(t)
    if not t then return true end
    local ok, it = pcall(function() return getScriptManager():FindItem(t) end)
    return ok and it ~= nil
end

local function listed(list, item)
    for _, e in ipairs(list) do
        if e.item == item then return true end
    end
    return false
end

local function append(lists, add, defaults, kind)
    for id, entries in pairs(add) do
        local list = lists[id]
        if list then
            for _, e in ipairs(entries) do
                if exists(e.item) and not listed(list, e.item) then
                    list[#list + 1] = e
                    local d = defaults and defaults[id]
                    if d then d[#d + 1] = Pool.Copy({ e }, kind)[1] end
                end
            end
        end
    end
end

function R.AddTraderStock()
    if R.traderStockAdded then return end
    R.traderStockAdded = true
    append(T.SELLS, R.SELLS, Pool and Pool.DEFAULT.sells, 'sells')
    append(T.BUYS, R.BUYS, Pool and Pool.DEFAULT.buys, 'buys')
    for id, jobs in pairs(R.MISSIONS) do
        local list = T.MISSIONS[id]
        if list then
            for _, e in ipairs(jobs) do
                if exists(e.item) then list[#list + 1] = e end
            end
        end
    end
end

R.AddTraderStock()

return R
