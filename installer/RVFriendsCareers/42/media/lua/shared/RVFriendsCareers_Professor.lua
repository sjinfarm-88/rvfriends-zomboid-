---@diagnostic disable: undefined-global
-- RVFriendsCareers: Professor (rvfriendscareers:rvf_professor). 42.22.2, 2026-12-13.
-- Start: the school classroom nearest the player's home start, from HydeCo Job Fair's own list of
-- teacher (school classroom) squares, read while the game runs (no Job Fair data is copied here).
-- Job Fair (3813029846) is on RVFriendsSP and RVFriendsSPMP; without it the professor starts at home.
require "RVFriendsCareers_Spawn"
local R = RVFCareers
local KEY = "rvf_professor"

R.PROF_SITES = R.PROF_SITES or {}   -- same table object stays registered; filled below

local function loadSchools()
    if #R.PROF_SITES > 0 then return #R.PROF_SITES end
    pcall(function() require "HydeCoJobFair_SpawnData" end)
    local jf = rawget(_G, "HydeCoJobFair")
    local spawns = type(jf) == "table" and jf.SPAWNS or nil
    if type(spawns) ~= "table" then return 0 end
    for town, lists in pairs(spawns) do
        local flat = type(lists) == "table" and lists.teacher or nil
        if type(flat) == "table" then
            for i = 1, #flat - 2, 3 do
                R.PROF_SITES[#R.PROF_SITES + 1] = { flat[i], flat[i + 1], flat[i + 2], town }
            end
        end
    end
    return #R.PROF_SITES
end

R.registerStart(KEY, R.PROF_SITES)
loadSchools()
if Events and Events.OnGameBoot then
    Events.OnGameBoot.Add(function()
        local n = loadSchools()
        R.log(KEY .. ": " .. tostring(n) .. " school classroom squares" .. (n == 0 and " (Job Fair not loaded: starts at home)" or ""))
    end)
end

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
