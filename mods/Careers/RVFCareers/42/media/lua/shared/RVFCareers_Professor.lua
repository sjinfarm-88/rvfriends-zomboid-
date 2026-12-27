require "RVFCareers_Spawn"
local R = RVFCareers
local KEY = "rvf_professor"

-- Sites: open floor in the classrooms of the map's schools (rooms named classroom in its .lotheader files), up to three a school
R.PROF_SITES = {
    { 1999, 6199, 0, "Brandenburg" },
    { 2017, 6199, 0, "Brandenburg" },
    { 2029, 6199, 0, "Brandenburg" },
    { 752, 9825, 0, "Ekron" },
    { 759, 9825, 0, "Ekron" },
    { 766, 9817, 0, "Ekron" },
    { 2222, 14330, 0, "Irvington" },
    { 2229, 14311, 0, "Irvington" },
    { 2250, 14310, 0, "Irvington" },
    { 6510, 5421, 0, "Riverside" },
    { 6494, 5414, 0, "Riverside" },
    { 6489, 5452, 1, "Riverside" },
    { 7187, 8165, 0, "Fallas Lake" },
    { 4727, 8025, 0, "Schoolhouse west of Fallas Lake" },
    { 4902, 7934, 0, "Schoolhouse west of Fallas Lake" },
    { 8346, 11598, 0, "Rosewood" },
    { 8356, 11621, 0, "Rosewood" },
    { 8334, 11624, 0, "Rosewood" },
    { 10006, 12727, 0, "March Ridge" },
    { 10038, 12744, 0, "March Ridge" },
    { 10037, 12722, 1, "March Ridge" },
    { 9995, 12645, 0, "March Ridge elementary" },
    { 9996, 12652, 0, "March Ridge elementary" },
    { 10004, 12649, 1, "March Ridge elementary" },
    { 10620, 9962, 0, "Muldraugh elementary" },
    { 10609, 9977, 0, "Muldraugh elementary" },
    { 10609, 9962, 1, "Muldraugh elementary" },
    { 10651, 9907, 0, "Muldraugh" },
    { 10641, 9904, 1, "Muldraugh" },
    { 10652, 9905, 1, "Muldraugh" },
    { 11306, 6773, 0, "West Point elementary" },
    { 11312, 6784, 0, "West Point elementary" },
    { 11312, 6794, 0, "West Point elementary" },
    { 12848, 4843, 0, "Valley Station elementary" },
    { 12858, 4854, 0, "Valley Station elementary" },
    { 12869, 4856, 0, "Valley Station elementary" },
    { 13807, 6686, 0, "Schoolhouse south of Valley Station" },
    { 12367, 3246, 0, "Louisville elementary" },
    { 12375, 3246, 0, "Louisville elementary" },
    { 12373, 3257, 0, "Louisville elementary" },
    { 12954, 3169, 0, "Louisville elementary, east" },
    { 12972, 3174, 0, "Louisville elementary, east" },
    { 12977, 3174, 0, "Louisville elementary, east" },
    { 13565, 2752, 0, "Louisville school, east" },
    { 13565, 2757, 0, "Louisville school, east" },
    { 13564, 2745, 1, "Louisville school, east" },
    { 12409, 1875, 0, "Louisville high school" },
    { 12421, 1875, 0, "Louisville high school" },
    { 12437, 1871, 0, "Louisville high school" },
    { 13009, 1708, 0, "Louisville high school, north-east" },
    { 13024, 1706, 0, "Louisville high school, north-east" },
    { 13009, 1727, 0, "Louisville high school, north-east" },
    { 12433, 2208, 0, "Louisville university" },
    { 12432, 2263, 0, "Louisville university" },
    { 12432, 2274, 0, "Louisville university" },
    { 12361, 2207, 0, "Louisville university, sciences" },
    { 12393, 2207, 0, "Louisville university, sciences" },
    { 12383, 2274, 0, "Louisville university, sciences" },
    { 12421, 2143, 0, "Louisville university, offices" },
    { 12413, 2147, 0, "Louisville university, offices" },
    { 12448, 2151, 0, "Louisville university, offices" },
}

R.registerStart(KEY, R.PROF_SITES)

local BOOKS = {
    "Base.BookCarpentry1", "Base.BookCarving1", "Base.BookCooking1", "Base.BookElectrician1", "Base.BookFarming1",
    "Base.BookFirstAid1", "Base.BookFishing1", "Base.BookFlintKnapping1", "Base.BookForaging1", "Base.BookGlassmaking1",
    "Base.BookMasonry1", "Base.BookMechanic1", "Base.BookMetalWelding1", "Base.BookBlacksmith1", "Base.BookPottery1",
    "Base.BookTailoring1", "Base.BookTrapping1", "Base.BookAiming1", "Base.BookReloading1", "Base.BookHusbandry1",
    "Base.BookButchering1", "Base.BookTracking1", "Base.BookLongBlade1", "Base.BookMaintenance1",
}

local function make(fullType)
    local ok, item = pcall(function() return instanceItem(fullType) end)
    if ok then return item end
    return nil
end

R.registerKit(KEY, function(player)
    local case = make("Base.Briefcase")
    local inner = nil
    pcall(function() inner = case and case:getItemContainer() end)
    local function put(fullType)
        local item = make(fullType)
        if not item then return end
        if inner then
            pcall(function() inner:AddItem(item) end)
        else
            R.give(player, item)
        end
    end
    put("Base.Notebook")
    put("Base.Pen")
    put("Base.Pencil")
    local a = ZombRand(#BOOKS) + 1
    local b = ZombRand(#BOOKS - 1) + 1
    if b >= a then b = b + 1 end
    put(BOOKS[a])
    put(BOOKS[b])
    if case then R.give(player, case) end
    R.give(player, make("Base.Glasses_Reading"))
end)

return R
