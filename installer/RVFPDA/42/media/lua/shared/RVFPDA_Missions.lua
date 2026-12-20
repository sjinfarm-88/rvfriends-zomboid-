local D = require 'PRPGE_StoryData'

RVFPDA = RVFPDA or {}
local R = RVFPDA

-- Each road mission: a mail names a place; once accepted it is marked on the map and the
-- reward (a cache in a container there, or a parked vehicle) appears when a survivor comes near.
R.ROAD = R.ROAD or {}
R.CAREER = R.CAREER or {}

local function addRoad(id, story, place)
    local s1 = { wait = story.wait or 24, hook = 'rvf_pick', deliver = true,
        opts = { { to = 'go', delay = 0.3 }, { to = 'no', delay = 0.5 } } }
    if story.need then s1.need = { [1] = story.need } end
    D.STORIES[id] = {
        start = 's1', from = story.from, timeout = 'timeout', weight = story.weight or 1,
        minDay = story.minDay, maxDay = story.maxDay, stages = story.stages, hours = story.hours,
        manual = story.manual,
        steps = {
            s1 = s1,
            go = { hook = 'rvf_arm', next = { to = 'lost', delay = story.hold or 72 } },
            found = { finish = 'done', gift = story.gift },
            lost = { finish = 'failed', fx = story.lostFx },
            no = { finish = 'done', silent = true },
            timeout = { finish = 'failed', silent = true },
        },
    }
    R.ROAD[id] = place
end
R.addRoad = addRoad

local BAND = { 450, 1100 }
local FAR = { 700, 1500 }

addRoad('rvf_jackknife', { from = 'Dale Whitcomb', minDay = 3, hours = { 7, 19 } },
    { kind = 'cache', likes = { 'gas', 'warehouse' }, band = BAND, loot = {
        { 'Base.TinnedBeans', 4 }, { 'Base.CannedChili', 3 }, { 'Base.WaterBottle', 3 },
        { 'Base.AxleNormalTire2', 1, 'Base.NormalTire1' } } })

addRoad('rvf_wagon', { from = 'Linda Moss', minDay = 5, hours = { 8, 20 } },
    { kind = 'vehicle', likes = { 'motel', 'house' }, band = BAND,
        vehicles = { 'Base.CarStationWagon', 'Base.CarNormal' }, fuel = { 0.25, 0.5 } })

addRoad('rvf_medrun', { from = 'Nurse Okafor', minDay = 4, hours = { 6, 22 } },
    { kind = 'cache', likes = { 'pharmacy', 'clinic', 'hospital' }, band = BAND, loot = {
        { 'Base.Bandage', 4 }, { 'Base.Antibiotics', 1 }, { 'Base.Pills', 2 },
        { 'Base.PillsVitamins', 1 }, { 'Base.FirstAidKit', 1 } } })

addRoad('rvf_wrecker', { from = 'Tommy Reyes', minDay = 10, hours = { 9, 18 },
        need = { { t = 'Base.CarBattery1', n = 1 } } },
    { kind = 'vehicle', likes = { 'garage', 'gas' }, band = FAR,
        vehicles = { 'Base.StepVan_Mechanic', 'Base.VanMechanic' }, fuel = { 0.4, 0.7 } })

addRoad('rvf_blind', { from = 'Earl Pruitt', minDay = 12, stages = { 2, 3, 4, 5 } },
    { kind = 'cache', likes = { 'gunstore', 'house' }, band = FAR, loot = {
        { 'Base.Shotgun', 1 }, { 'Base.ShotgunShellsBox', 2 }, { 'Base.BeefJerky', 2 }, { 'Base.Matches', 1 } } })

addRoad('rvf_pickup', { from = 'June Halvorsen', minDay = 7, hours = { 10, 19 } },
    { kind = 'vehicle', likes = { 'house', 'garage' }, band = BAND,
        vehicles = { 'Base.PickUpTruck', 'Base.PickUpVan' }, fuel = { 0.2, 0.45 } })

addRoad('rvf_hamshack', { from = 'W4KNX', minDay = 6, hours = { 18, 2 } },
    { kind = 'cache', likes = { 'house', 'office' }, band = BAND, loot = {
        { 'Base.HamRadio1', 1 }, { 'Base.WalkieTalkie2', 2 }, { 'Base.Battery', 4 } } })

addRoad('rvf_campsite', { from = 'Marisol Tate', minDay = 4, hours = { 7, 18 } },
    { kind = 'cache', likes = { 'gas', 'house' }, band = BAND, loot = {
        { 'NomadBedding.SleepingPad', 1, 'Base.Rope' }, { 'CampingStovePrototype.CampingStove', 1, 'Base.Lantern_Propane' },
        { 'Base.NomadCampingLantern', 1, 'Base.HandTorch' }, { 'Base.Rope', 1 }, { 'Base.TinnedBeans', 2 } } })

addRoad('rvf_offroad', { from = 'Buck Lyle', minDay = 15, stages = { 2, 3, 4, 5 } },
    { kind = 'vehicle', likes = { 'gunstore', 'house', 'gas' }, band = FAR,
        vehicles = { 'Base.OffRoad', 'Base.SUV' }, fuel = { 0.3, 0.6 } })

addRoad('rvf_toolbox', { from = 'Gene Albrecht', minDay = 8, hours = { 8, 17 } },
    { kind = 'cache', likes = { 'garage', 'hardware' }, band = BAND, loot = {
        { 'Base.Toolbox_Mechanic', 1 }, { 'Base.Wrench', 1 }, { 'Base.Jack', 1 }, { 'Base.TirePump', 1 },
        { 'Base.LugWrench', 1 }, { 'Base.Jumpstarter', 1, 'Base.CarBattery1' }, { 'Base.LongHose', 1, 'Base.RubberHose' } } })

addRoad('rvf_lostconvoy', { from = 'Sgt. Dana Ruiz', minDay = 18, stages = { 2, 3, 4, 5 } },
    { kind = 'cache', likes = { 'warehouse', 'supermarket', 'gas' }, band = FAR, loot = {
        { 'Base.CannedCorn', 4 }, { 'Base.Coffee2', 2 }, { 'Base.BeefJerky', 3 },
        { 'Base.PeanutButter', 1 }, { 'Base.Crisps', 2 }, { 'Base.WaterBottle', 4 } } })

addRoad('rvf_churchvan', { from = 'Pastor Abe Cole', minDay = 9, hours = { 8, 20 },
        need = { { t = 'Base.TinnedBeans', n = 2 } } },
    { kind = 'vehicle', likes = { 'church', 'house' }, band = BAND,
        vehicles = { 'Base.Van', 'Base.StepVan' }, fuel = { 0.3, 0.5 } })

-- Career dispatch: started by our server for survivors of that career, stage 2 after stage 1 has ended.
local function addCareer(id, career, stage, story, place)
    story.manual = true
    story.weight = 0
    addRoad(id, story, place)
    R.CAREER[#R.CAREER + 1] = { id = id, career = career, stage = stage, minDay = story.startDay or 2, gap = story.gap or 72 }
end

addCareer('rvf_semi1', 'rvf_semidriver', 1, { from = 'Dispatch, Route 31W', startDay = 2, gift = { { t = 'Base.MoneyBundle', n = 1 } } },
    { kind = 'cache', likes = { 'garage', 'warehouse', 'gas' }, band = FAR, loot = {
        { 'Base.AxleNormalTire2', 2, 'Base.NormalTire1' }, { 'Base.DoubleNormalTire2', 2, 'Base.NormalTire1' },
        { 'Base.LugWrench', 1 } } })

addCareer('rvf_semi2', 'rvf_semidriver', 2, { from = 'Dispatch, Route 31W', gap = 96, gift = { { t = 'Base.MoneyBundle', n = 2 } } },
    { kind = 'cache', likes = { 'warehouse', 'supermarket' }, band = FAR, loot = {
        { 'Base.TinnedBeans', 6 }, { 'Base.CannedCorn', 4 }, { 'Base.DuctTape', 2 }, { 'Base.Rope', 2 },
        { 'Base.WaterBottle', 4 } } })

addCareer('rvf_nomad1', 'rvf_nomad', 1, { from = 'Campground Host', startDay = 2 },
    { kind = 'cache', likes = { 'gas', 'motel' }, band = BAND, loot = {
        { 'NomadBedding.DownQuiltOliveGray', 1, 'Base.Rope' }, { 'NomadicCoolerPrototype.NomadicCooler', 1, 'Base.WaterBottle' },
        { 'CampingChairsPrototype.RegularChairFolded', 1, 'Base.Matches' }, { 'Base.Lantern_Propane', 1 } } })

addCareer('rvf_nomad2', 'rvf_nomad', 2, { from = 'Campground Host', gap = 96 },
    { kind = 'cache', likes = { 'hardware', 'garage', 'warehouse' }, band = FAR, loot = {
        { 'LiveWire.DeepCycleBattery', 1, 'Base.CarBattery1' }, { 'LiveWire.SolarCell', 2, 'Base.Battery' },
        { 'LiveWater.WaterFilter', 1, 'Base.RubberHose' }, { 'LiveWire.VoltageTester', 1, 'Base.DuctTape' } } })

addCareer('rvf_prof1', 'rvf_professor', 1, { from = 'Dean Margaret Hale', startDay = 2 },
    { kind = 'cache', likes = { 'school', 'office' }, band = BAND, loot = {
        { 'Base.BookMechanic1', 1 }, { 'Base.MechanicMag2', 1 }, { 'Base.Notebook', 2 }, { 'Base.Pencil', 2 } } })

addCareer('rvf_prof2', 'rvf_professor', 2, { from = 'Dean Margaret Hale', gap = 96, gift = { { t = 'Base.MoneyBundle', n = 1 } } },
    { kind = 'cache', likes = { 'school', 'office', 'church' }, band = FAR, loot = {
        { 'Base.SheetPaper2', 5 }, { 'Base.Notebook', 2 }, { 'Base.MuldraughMap', 1, 'Base.Map' },
        { 'Base.WalkieTalkie2', 1 } } })

local info = getModInfoByID("RVFPDA")
print("[RVFPDA] " .. tostring(info and info:getModVersion()) .. " ready")

return R
