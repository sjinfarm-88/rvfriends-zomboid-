local MEDIA = "mods/Body/RVFBody/42/media/"
local ROOT = MEDIA .. "lua/"
local failed = 0
local function check(ok, name)
    print((ok and "ok    " or "FAIL  ") .. name)
    if not ok then failed = failed + 1 end
end
local function read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end
function getModInfoByID() return nil end
SandboxVars = { RVFBody = {} }
local loaded = { RVFBody_Server = true }
function require(name)
    if loaded[name] then return loaded[name] end
    loaded[name] = true
    dofile(ROOT .. "shared/" .. name .. ".lua")
    return RVFBody
end
require "RVFBody/Worn"
local B = RVFBody

local function set(...)
    local has = {}
    for _, v in ipairs({ ... }) do has[v] = true end
    return { contains = function(_, v) return has[v] == true end }
end
BloodBodyPartType = { Back = "Back", Head = "Head", Neck = "Neck" }
BloodClothingType = { FullHelmet = "FullHelmet" }
ItemBodyLocation = setmetatable({ get = function(id) return id end }, { __index = function(_, k) return k end })
ResourceLocation = { of = function(id) return id end }
function instanceof(o, kind) return o.kind == kind end

local worn = {}
local function wear(place, itemType, parts, more)
    more = more or {}
    worn = { {
        kind = more.kind or "Clothing", place = place,
        getType = function() return itemType end,
        isHidden = function() return more.hidden == true end,
        getCoveredParts = function() return set((table.unpack or unpack)(parts or {})) end,
        getBloodClothingType = function() return set(more.blood) end,
        getClothingItem = function() return { isHat = function() return more.hat == true end } end,
    } }
end
local player = {
    getWornItem = function(_, place) for _, i in ipairs(worn) do if i.place == place then return i end end end,
    getWornItems = function() return { size = function() return #worn end, getItemByIndex = function(_, i) return worn[i + 1] end } end,
}
local rec = { slots = {
    eyes = { item = "RVFBody.OpticImplant", tier = "crude" },
    ears = { item = "RVFBody.AudioEnhancer", tier = "military" },
    spine = { item = "RVFBody.SpinalDampener", tier = "prototype" },
    heart = { item = "RVFBody.SyntheticHeart", tier = "crude" },
} }
local function shows(slotId) return B.wornPart(rec, slotId, player) end

check(shows("eyes") == "RVFBody.Worn_Eyes_crude" and shows("ears") == "RVFBody.Worn_Ears_military" and shows("spine") == "RVFBody.Worn_Spine_prototype", "each grade shows its own part")
check(shows("heart") == nil and shows("liver") == nil, "a heart or an empty slot shows nothing")
rec.slots.ears.tier = nil
check(shows("ears") == "RVFBody.Worn_Ears_medical", "an old save's part without a grade is a medical one")
check(B.wornPart({ slots = { ears = { item = "RVFBody.ElvenEarGraft" } } }, "ears", player) == nil, "living grafts show no machine")

wear("SHIRT", "Shirt_Denim", { "Back", "Neck" })
check(shows("spine") == nil and shows("eyes") and shows("ears"), "a shirt hides the spine only")
wear("BACK", "Bag_Schoolbag", { "Back" }, { kind = "InventoryContainer" })
check(shows("spine") ~= nil, "a backpack does not")
wear("ZED_DMG", "SubdermalPlating", { "Back" }, { hidden = true })
check(shows("spine") ~= nil, "nor does the armour under the skin")
wear("MASK_EYES", "Hat_GasMask", { "Head" }, { hat = false })
check(shows("eyes") == nil and shows("ears"), "a gas mask hides the eye")
wear("EYES", "Glasses_SkiGoggles", { "Head" })
check(shows("eyes") == nil, "so do ski goggles")
wear("EYES", "Glasses_Aviators")
check(shows("eyes") ~= nil, "but not sunglasses")
wear("MASK", "Hat_BalaclavaFull", { "Head" }, { hat = true })
check(shows("ears") == nil and shows("eyes"), "a balaclava hides the ear")
wear("MASK", "Hat_SurgicalMask", { "Head" })
check(shows("ears") ~= nil, "a surgical mask does not")
wear("HAT", "Hat_BaseballCap", {}, { hat = true })
check(shows("ears") ~= nil and shows("eyes"), "a cap hides nothing")
wear("HAT", "Hat_CrashHelmet_Stars", { "Head" }, { hat = true, blood = "FullHelmet" })
check(shows("ears") == nil and shows("eyes"), "a crash helmet without a visor hides the ear")
wear("HAT", "Hat_EarMuffs", { "Head" }, { hat = true })
check(shows("ears") == nil, "ear muffs hide it too")
wear("FULL_HAT", "Hat_CrashHelmetFULL_Black", { "Head" }, { hat = true })
check(shows("ears") == nil and shows("eyes") == nil, "a full helmet hides both")
wear("FULL_HAT", "Hat_FootballHelmet_Blue", { "Head" }, { hat = true })
check(shows("ears") == nil and shows("eyes"), "a football helmet is open in front")
wear("rvfbody:cloakhood", "ElvenCloakHood", {})
check(shows("ears") == nil and shows("eyes"), "our own hood covers the ear")
for place, slot in pairs({ HAT = "ears", FULL_HAT = "eyes", EYES = "eyes" }) do
    wear(place, "StorageHelmet", {}, { kind = "InventoryContainer" })
    worn[1].getCoveredParts = nil
    local ok, err = pcall(shows, slot)
    check(ok, "another mod's " .. place .. " item that is no clothing breaks nothing" .. (ok and "" or ": " .. tostring(err)))
end
worn = {}

local function human(...)
    local list = { ... }
    return {
        list = list,
        getBodyVisuals = function()
            return { size = function() return #list end, get = function(_, i) return { getItemType = function() return list[i + 1] end } end }
        end,
        removeBodyVisualFromItemType = function(_, t) for i, v in ipairs(list) do if v == t then table.remove(list, i) return end end end,
        addBodyVisualFromItemType = function(_, t) table.insert(list, t) return {} end,
    }
end
local h = human("Base.Wound_Chest_Bite_Male", "RVFBody.Worn_Eyes_crude", "RVFBodyModel.Head_F_Ruth", "RVFBody.Worn_Spine_military")
check(B.wearParts(h, { ["RVFBody.Worn_Eyes_medical"] = true }) and table.concat(h.list, " ") == "Base.Wound_Chest_Bite_Male RVFBodyModel.Head_F_Ruth RVFBody.Worn_Eyes_medical", "a better part replaces the old one, wounds and heads stay")
check(not B.wearParts(h, { ["RVFBody.Worn_Eyes_medical"] = true }) and #h.list == 3, "nothing is sent when nothing changed")

local handlers, sent = {}, 0
Events = setmetatable({}, { __index = function(_, name) return { Add = function(fn) handlers[name] = fn end } end })
function isClient() return false end
function isServer() return true end
function sendHumanVisual() sent = sent + 1 end
local ann = human()
player.isDead = function() return false end
player.getHumanVisual = function() return ann end
B.Server = {
    record = function() return rec end, players = function() return { player } end,
    user = function() return "ann" end, isPlayer = function(p) return p == player end,
}
dofile(ROOT .. "server/RVFBody_Worn.lua")
B.noteSlots("bob", rec)
check(sent == 0 and #ann.list == 0, "somebody else's operation changes nothing")
B.noteSlots("ann", rec)
check(sent == 1 and #ann.list == 3, "after an operation all three parts go on, sent once")
handlers.EveryOneMinute()
check(sent == 1, "a quiet minute sends nothing")
wear("SHIRT", "Shirt_Denim", { "Back" })
player.kind = "IsoPlayer"
handlers.OnClothingUpdated(player)
check(sent == 2 and #ann.list == 2, "putting on a shirt takes the spine off the body at once")
handlers.OnClothingUpdated({ kind = "IsoZombie" })
check(sent == 2, "a zombie's clothes don't matter")

local scripts, guids = read(MEDIA .. "scripts/rvfbody_worn.txt"), read(MEDIA .. "fileGuidTable.xml")
for _, kind in pairs(B.WORN_KINDS) do
    for tier in pairs(B.WORN_TIERS) do
        local name = kind .. "_" .. tier
        local xml = read(MEDIA .. "clothing/clothingItems/RVFBody_Worn_" .. name .. ".xml") or ""
        local guid = xml:match("<m_GUID>([^<]+)</m_GUID>")
        local complete = scripts:find("item Worn_" .. name .. "\n", 1, true) and scripts:find("ClothingItem = RVFBody_Worn_" .. name .. ",", 1, true)
            and guid and guids:find("RVFBody_Worn_" .. name .. ".xml</path>%s*<guid>" .. guid:gsub("%-", "%%-")) and read(MEDIA .. "textures/Clothes/RVFWorn/" .. name .. ".png")
        for path in xml:gmatch("Model>media\\([^<]+)<") do
            local mesh = MEDIA .. path:gsub("\\", "/")
            local table_ = read((mesh:gsub("%.x$", ".fits"))) or ""
            complete = complete and read(mesh) and table_:sub(1, 4) == "RVFF" and table_:find(mesh:find("/F_", 1, true) and "F_ElfSlender" or "M_Average", 1, true)
        end
        check(complete, name .. " has its item, clothing file, meshes, fit tables and picture")
    end
end

if failed > 0 then print(failed .. " failed") os.exit(1) end
print("all passed")
