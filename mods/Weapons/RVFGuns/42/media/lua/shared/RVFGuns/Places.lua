local Places = {}

-- Chance in percent that a found gun is as issued (A), used (B) or neglected (C).
Places.wear = {
    home = { A = 35, B = 50, C = 15 },
    garage = { A = 25, B = 50, C = 25 },
    store = { A = 90, B = 9, C = 1 },
    collector = { A = 55, B = 35, C = 10 },
    hunter = { A = 50, B = 40, C = 10 },
    ranger = { A = 75, B = 22, C = 3 },
    police = { A = 80, B = 18, C = 2 },
    state_police = { A = 88, B = 11, C = 1 },
    swat = { A = 92, B = 8, C = 0 },
    army = { A = 85, B = 14, C = 1 },
    prison = { A = 70, B = 27, C = 3 },
    security = { A = 45, B = 45, C = 10 },
    crime = { A = 10, B = 50, C = 40 },
    survivor = { A = 25, B = 50, C = 25 },
}

local lists = {
    army = {
        "ArmyStorageAmmunition", "ArmyStorageGuns",
    },
    crime = {
        "BarCounterWeapon", "BurglarTools", "DrugLabGuns", "DrugShackWeapons", "PoliceEvidence",
    },
    home = {
        "BedroomDresser", "BedroomDresserClassy", "BedroomDresserRedneck", "BedroomSidetable",
        "BedroomSidetableClassy", "BedroomSidetableRedneck", "ClosetInstruments", "ClosetShelfGeneric",
        "ClosetSportsEquipment", "DresserGeneric", "OfficeDeskStressed", "PlankStashGun", "SafehouseBin_Late",
        "SafehouseFreezer_Late", "SafehouseFridge_Late", "SafehouseMedical_Late", "SafehouseStove_Late",
        "SurvivalGear", "WardrobeClassy", "WardrobeGeneric", "WardrobeRedneck",
    },
    survivor = {
        "FirearmWeapons", "FirearmWeapons_Mid", "FirearmWeapons_Late",
    },
    garage = {
        "GarageFirearms",
    },
    store = {
        "GunStoreAmmunition", "GunStoreGuns", "GunStoreMagsAmmo", "GunStorePistols", "GunStoreRifles",
        "GunStoreShotguns", "PawnShopGuns",
    },
    hunter = {
        "Hunter", "HuntingLockers", "Trapper",
    },
    collector = {
        "PawnShopGunsSpecial",
    },
    state_police = {
        "PoliceCaptainDesk", "PoliceStateOutfit", "PoliceStateTools",
    },
    police = {
        "PoliceDesk", "PoliceOutfit", "PoliceStorageAmmunition", "PoliceStorageGuns", "PoliceTools",
    },
    prison = {
        "PrisonStorageGuns",
    },
    ranger = {
        "RangerDesk", "RangerOutfit", "RangerStorageGuns", "RangerTools",
    },
    security = {
        "SecurityDesk", "SecurityLockers",
    },
    swat = {
        "SWATStorageAmmunition", "SWATStorageGuns",
    },
}

local placeOfList = {}
Places.ofList = placeOfList
for place, names in pairs(lists) do
    for _, name in ipairs(names) do placeOfList[name] = place end
end

-- For cars, dead bodies and bags, by the name of the car, outfit or bag. The first match counts.
local names = {
    { "SWAT", "swat" }, { "PoliceState", "state_police" }, { "StatePolice", "state_police" }, { "Police", "police" },
    { "Sheriff", "police" }, { "Detective", "police" }, { "Army", "army" }, { "Military", "army" }, { "ALICE", "army" },
    { "Prison", "prison" }, { "Ranger", "ranger" }, { "Hunt", "hunter" }, { "Security", "security" },
    { "Bandit", "crime" }, { "Robber", "crime" }, { "Mob", "crime" }, { "Biker", "crime" }, { "Surviv", "survivor" },
}

local function byRoom(room)
    local best, most, count = nil, 0, {}
    for _, entry in ipairs(room.procList or {}) do
        local place = placeOfList[entry.name]
        if place then
            count[place] = (count[place] or 0) + 1
            if count[place] > most then best, most = place, count[place] end
        end
    end
    return best
end

function Places.of(roomName, containerType, distributions)
    local room = distributions and distributions[roomName]
    local container = room and (room[containerType] or room.other or room.all)
    local place = container and byRoom(container)
    if place then return place end
    for _, name in ipairs(names) do
        if roomName:find(name[1], 1, true) or containerType:find(name[1], 1, true) then return name[2] end
    end
    return "home"
end

return Places
