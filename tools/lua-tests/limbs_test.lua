local GAME = dofile("tools/lua-tests/game.lua")
local same, check = GAME.same, GAME.check
local MOD = "mods/Body/RVFLimbs/42/media/"

local function read(path)
    local file = assert(io.open(path))
    local text = file:read("*a")
    file:close()
    return text
end

local script = read(MOD .. "scripts/rvflimbs_items.txt")
local itemsMade = {}
for name, body in script:gmatch("item ([%w_]+)%s*(%b{})") do
    itemsMade["RVFLimbs." .. name] = { location = body:match("BodyLocation = rvflimbs:([%w_]+)"), clothing = body:match("ClothingItem = ([%w_]+)") }
end
function getScriptManager() return { FindItem = function(_, name) return itemsMade[name] end } end
function instanceof(o, class) return o.class == class or class == "Clothing" and o.covers ~= nil end

ItemBodyLocation = { LONG_SKIRT = "longskirt", SKIRT = "skirt", LONG_DRESS = "longdress", BATH_ROBE = "bathrobe" }
local partIndex = {}
for i, name in ipairs({ "Hand_L", "Hand_R", "ForeArm_L", "ForeArm_R", "UpperArm_L", "UpperArm_R", "Torso_Upper", "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R" }) do
    partIndex[name] = { index = function() return i end }
end
BloodBodyPartType = partIndex

local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end, getItemByIndex = function(_, i) return t[i + 1] end } end

local function garment(name, model, covers, location)
    local parts = {}
    for i, part in ipairs(covers) do parts[i] = partIndex[part] end
    return { covers = covers, getFullType = function() return name end, getBodyLocation = function() return location or "x" end,
        getClothingItem = function() return { getModel = function() return model end } end, getCoveredParts = function() return list(parts) end }
end

local ARMS = { "UpperArm_L", "ForeArm_L", "UpperArm_R", "ForeArm_R", "Torso_Upper" }
local LEGS = { "UpperLeg_L", "LowerLeg_L", "UpperLeg_R", "LowerLeg_R" }
local tee = garment("Base.Tshirt", "", { "UpperArm_L", "UpperArm_R", "Torso_Upper" })
local longSleeves = garment("Base.Shirt", "", ARMS)
local jacket = garment("Base.Jacket_Padded", "skinned/jacket", ARMS)
local gloves = garment("Base.Gloves_Leather", "skinned/gloves", { "Hand_L", "Hand_R" })
local longJohns = garment("Base.LongJohns", "", LEGS)
local sandals = garment("Base.Shoes_Sandals", "skinned/sandals", { "Foot_L", "Foot_R" })
local poncho = garment("Base.PonchoGreenDOWN", "skinned/poncho", ARMS)
local paintedGloves = garment("Base.Gloves_LeatherGloves", "", { "Hand_L", "Hand_R" })
local paintedBoots = garment("Base.Shoes_BlackBoots", "", { "Foot_L", "Foot_R" })
local army = garment("Base.Trousers_Army", "skinned/trousers", LEGS)
local shorts = garment("Base.Shorts", "skinned/shorts", { "UpperLeg_L", "UpperLeg_R" })
local skirt = garment("Base.Skirt_Long", "", LEGS, "longskirt")
local shortSkirt = garment("Base.Skirt_Short", "", { "UpperLeg_L", "UpperLeg_R" }, "skirt")
local weddingDress = garment("Base.WeddingDress", "skinned/dress", LEGS, "longdress")
local bathrobe = garment("Base.LongCoat_Bathrobe", "skinned/robe", LEGS, "bathrobe")
local boots = garment("Base.Shoes_ArmyBoots", "skinned/boots", { "Foot_L", "Foot_R" })

local slotHandlers, registered, implants = {}, {}, {}
local records = {}
RVFBody = {
    registerSlot = function(id, def) registered[id] = def end,
    registerImplant = function(item, def) implants[item] = def end,
    onSlotChange = function(f) table.insert(slotHandlers, f) end,
    Server = { record = function(player) return records[player] end },
}
local real = require
function require(name)
    if name:find("^RVFLimbs/") then return dofile(MOD .. "lua/shared/" .. name .. ".lua") end
end

GAME.server = true
local sent = {}
function sendAddItemToContainer(_, item) table.insert(sent, "+" .. item.type) end
function sendRemoveItemFromContainer(_, item) table.insert(sent, "-" .. item.type) end
function sendClothing() end
local bag = {}
local inventory = {}
function inventory:AddItem(item) item.container = self; table.insert(bag, item) end
function inventory:Remove(item)
    for i, held in ipairs(bag) do
        if held == item then table.remove(bag, i) return end
    end
end
function inventory:getAllEvalRecurse(f)
    local out = {}
    for _, item in ipairs(bag) do if f(item) then out[#out + 1] = item end end
    return list(out)
end
function instanceItem(type)
    if not itemsMade[type] then return nil end
    return { type = type, getFullType = function() return type end, getBodyLocation = function() return itemsMade[type].location end,
        getContainer = function(self) return self.container end }
end
local clothes, worn, dead = {}, {}, false
local me = { getUsername = function() return "me" end, getInventory = function() return inventory end, isDead = function() return dead end }
function me:getWornItems()
    local all = {}
    for _, item in ipairs(clothes) do all[#all + 1] = item end
    for _, item in pairs(worn) do all[#all + 1] = item end
    return list(all)
end
function me:setWornItem(location, item) worn[location] = item end
function me:removeWornItem(item) worn[item:getBodyLocation()] = nil end
function me:isEquippedClothing(item) return worn[item:getBodyLocation()] == item end
GAME.players[1] = me

dofile(MOD .. "lua/server/RVFLimbs_Server.lua")
require = real
local L = RVFLimbs

local function wanted(record, ...)
    local out = {}
    for location, item in pairs(L.wanted(record, L.coveredPieces(list({ ... })))) do out[#out + 1] = location .. "=" .. item:gsub("^RVFLimbs%.Worn_", "") end
    table.sort(out)
    return table.concat(out, " ")
end
local function fitted(slot, item) return { slots = { [slot] = { item = "RVFLimbs." .. item } }, gone = { [slot] = true } } end

local arm, leg = fitted("arm_l", "ShellArm_L"), fitted("leg_r", "ShellLeg_R")
local OUR_BOTH, OUR_FEET = "arm_l=ShellArm_L hand_l=ShellHand_L", "foot_r=ShellFoot_R leg_r=ShellLeg_R"
local BOTH, FEET = "arm_l=ShellArm_L half=Half_LAH hand_l=ShellHand_L", "foot_r=ShellFoot_R half=Half_RLH leg_r=ShellLeg_R"
local ourBody = false
RVFBodyModel = { wearsOurBody = function() return ourBody end }
same(wanted({}), "", "a whole body wears nothing of ours")
same(wanted(arm), BOTH, "a fitted arm is two pieces")
same(wanted(arm, tee), BOTH, "T-shirt: all of the arm shows")
same(wanted(arm, jacket), "hand_l=ShellHand_L", "a jacket hides the arm, not the hand")
same(wanted(arm, gloves), "arm_l=ShellArm_L half=Half_LAH", "gloves with a model hide the hand")
same(wanted(arm, jacket, gloves), "", "jacket and gloves hide it all")
same(wanted(leg, army), "foot_r=ShellFoot_R", "military trousers hide the leg")
same(wanted(leg, shorts), FEET, "shorts leave the leg on show")
same(wanted(leg, shortSkirt), FEET, "a short skirt leaves the leg on show")
same(wanted(leg, bathrobe), FEET, "an open robe leaves the leg on show")
same(wanted(leg, army, boots), "", "trousers and boots hide the whole leg")
same(wanted(leg, army, sandals), "foot_r=ShellFoot_R", "sandals leave the foot on show")
same(wanted(arm, poncho), BOTH, "a poncho leaves the arm on show")
for _, ours in ipairs({ false, true }) do
    ourBody = ours
    local body = ours and "our body: " or "the game's body: "
    same(wanted(arm, longSleeves), ours and OUR_BOTH or "hand_l=ShellHand_L", body .. "painted sleeves")
    same(wanted(leg, longJohns), ours and OUR_FEET or "foot_r=ShellFoot_R", body .. "painted trousers")
    same(wanted(arm, tee, paintedGloves), ours and OUR_BOTH or "arm_l=ShellArm_L half=Half_LAH", body .. "painted gloves on a bare arm")
    same(wanted(arm, jacket, paintedGloves), "", body .. "jacket and painted gloves hide it all")
    same(wanted(leg, army, paintedBoots), "", body .. "trousers and painted boots hide it all")
    for name, long in pairs({ ["a long skirt"] = skirt, ["a wedding dress"] = weddingDress }) do
        same(wanted(leg, long), "foot_r=ShellFoot_R", body .. name .. " hides the leg, not the foot")
        same(wanted(leg, long, army), "foot_r=ShellFoot_R", body .. name .. " over trousers as well")
        same(wanted({ gone = { leg_r = true } }, long), "no_foot_r=NoFoot_R", body .. "no stump under " .. name)
    end
end
ourBody = false
local gone = { gone = { arm_l = true } }
same(wanted(gone), "arm_l=StumpArm_L half=Half_LA over=Over_LA", "a stump also cuts painted sleeves and gloves")
same(wanted(gone, longSleeves, paintedGloves), "arm_l=StumpArm_L half=Half_LA over=Over_LA", "and keeps doing so under them")
same(wanted(gone, jacket), "arm_l=StumpArm_L half=Half_LA no_hand_l=NoHand_L", "under a jacket only the glove goes, not the sleeve")
same(wanted(fitted("arm_r", "HookArm_R")), "arm_r=HookArm_R half=Half_RA hand_r=HookHand_R", "a limb from below the elbow brings its skin masks")
same(wanted({ slots = { leg_l = { item = "RVFLimbs.PegLeg_L" } }, gone = { leg_l = true, arm_l = true, arm_r = true, leg_r = true } }),
    "arm_l=StumpArm_L arm_r=StumpArm_R foot_l=PegFoot_L half=Half_LA_RA_LL_RL leg_l=PegLeg_L leg_r=StumpLeg_R over=Over_LA_RA_RL", "four half limbs share one mask folder")
same(wanted(fitted("arm_l", "ShellArm_R")), "arm_l=StumpArm_L half=Half_LA over=Over_LA", "a right arm in the left slot isn't drawn")

ourBody = true
same(wanted(gone), "arm_l=StumpArm_L", "our body ends at the cut by itself, so a stump brings no skin masks")
same(wanted(gone, jacket), "arm_l=StumpArm_L no_hand_l=NoHand_L", "nor under a jacket")
same(wanted(fitted("arm_r", "HookArm_R")), "arm_r=HookArm_R hand_r=HookHand_R", "nor does a limb from below the elbow")
same(wanted({ slots = { leg_l = { item = "RVFLimbs.PegLeg_L" } }, gone = { leg_l = true, arm_r = true } }),
    "arm_r=StumpArm_R foot_l=PegFoot_L leg_l=PegLeg_L", "nor two of them together")
ourBody = false

same(wanted(fitted("leg_l", "LegendLeg_L")), "foot_l=LegendFoot_L half=Half_LLH leg_l=LegendLeg_L", "a legendary leg ends the skin in the thigh")
same(wanted({ slots = { arm_l = { item = "RVFLimbs.HookArm_L" }, leg_r = { item = "RVFLimbs.PegLeg_R" } } }, tee, shorts),
    "arm_l=HookArm_L foot_r=PegFoot_R half=Half_LA_RL hand_l=HookHand_L leg_r=PegLeg_R", "hook arm and peg leg share a folder")
same(wanted({ slots = { arm_l = { item = "RVFLimbs.PlateArm_L" }, leg_r = { item = "RVFLimbs.PylonLeg_R" } } }, longSleeves, shorts),
    "foot_r=PylonFoot_R half=Half_RL hand_l=PlateHand_L leg_r=PylonLeg_R", "an arm hidden by its sleeve gives no code")
same(wanted(fitted("arm_l", "HookArm_L"), jacket), "hand_l=HookHand_L", "neither does a hook arm under a jacket")
same(wanted(fitted("leg_l", "LegendLeg_L"), skirt), "foot_l=LegendFoot_L", "nor a leg under a long skirt")
local function stumps(record, ...)
    local out = {}
    for location, item in pairs(L.wanted(record, L.coveredPieces(list({ ... })), { arm_l = true })) do out[#out + 1] = location .. "=" .. item:gsub("^RVFLimbs%.Worn_", "") end
    table.sort(out)
    return table.concat(out, " ")
end
same(stumps(gone), "arm_l=StumpArmHigh_L half=Half_LAH over=Over_LAH", "a high stump ends the skin and painted sleeves in the upper arm")
same(stumps(gone, jacket), "arm_l=StumpArmHigh_L half=Half_LAH no_hand_l=NoHand_L", "but leaves a jacket's sleeve")
same(stumps({ gone = { arm_l = true, arm_r = true } }), "arm_l=StumpArmHigh_L arm_r=StumpArm_R half=Half_LAH_RA over=Over_LAH_RA", "a high and a low stump together")
same(stumps({ gone = { arm_l = true, leg_r = true } }, shorts), "arm_l=StumpArmHigh_L half=Half_LAH_RL leg_r=StumpLeg_R over=Over_LAH_RL", "a high arm stump and a low leg stump")
ourBody = true
same(stumps(gone), "arm_l=StumpArmHigh_L", "on our body a high stump needs no more")
same(stumps(gone, jacket), "arm_l=StumpArmHigh_L no_hand_l=NoHand_L", "and under a jacket only the glove goes")
ourBody = false
for design, facts in pairs(L.DESIGNS) do
    for _, slot in ipairs(L.SLOTS) do
        local item = "RVFLimbs." .. design .. slot.kind .. "_" .. slot.side
        if itemsMade[item] then
            check(itemsMade[L.wornType(design, slot.kind, slot.side)] and itemsMade[L.wornType(design, slot.tipKind, slot.side)], item .. " has both pieces")
        end
    end
end
for _, slot in ipairs(L.SLOTS) do
    for _, item in ipairs({ L.wornType("Stump", slot.kind, slot.side), L.wornType("Stump", slot.kind .. "High", slot.side), L.wornType("No", slot.tipKind, slot.side) }) do
        check(itemsMade[item], item .. " exists")
    end
    check(not itemsMade[L.wornType("No", slot.kind, slot.side)], "nothing hides a whole " .. slot.id .. " any more")
end
local function masksOf(item)
    local masks = {}
    for part in read(MOD .. "clothing/clothingItems/" .. itemsMade[item].clothing .. ".xml"):gmatch("<m_Masks>(%d+)</m_Masks>") do masks[#masks + 1] = part end
    return table.concat(masks, " ")
end
for i, slot in ipairs(L.SLOTS) do
    for _, design in ipairs({ "Hook", "Pylon", "Shell", "Stump" }) do
        for _, high in ipairs({ "", "High" }) do
            local upper = L.wornType(design, slot.kind .. high, slot.side)
            if itemsMade[upper] then same(masksOf(upper), "", upper .. " hides no part of the body") end
        end
        local tip = L.wornType(design, slot.tipKind, slot.side)
        if itemsMade[tip] then same(masksOf(tip), tostring(2 + 2 * i), tip .. " hides the one under it") end
    end
end
local mixes = { "" }
for _, slot in ipairs(L.SLOTS) do
    local longer = {}
    for _, mix in ipairs(mixes) do
        for _, code in ipairs({ "", "_" .. slot.mix, "_" .. slot.mix .. "H" }) do longer[#longer + 1] = mix .. code end
    end
    mixes = longer
end
local made, missing = 0, {}
for _, mix in ipairs(mixes) do
    for _, kind in ipairs(mix == "" and {} or { "Half", "Over" }) do
        local item = "RVFLimbs.Worn_" .. kind .. mix
        local folder = "<m_UnderlayMasksFolder>media/textures/Clothes/RVFLimbs/Masks/Half" .. mix .. "</m_UnderlayMasksFolder>"
        if itemsMade[item] and read(MOD .. "clothing/clothingItems/" .. itemsMade[item].clothing .. ".xml"):find(folder, 1, true) then
            made = made + 1
        else
            missing[#missing + 1] = item
        end
    end
end
same(made, 160, "80 Half and 80 Over items, each with its mask folder" .. (missing[1] and ", missing " .. missing[1] or ""))

local function onMe()
    local out = {}
    for _, item in pairs(worn) do out[#out + 1] = (item.type:gsub("^RVFLimbs%.Worn_", "")) end
    table.sort(out)
    return table.concat(out, " ")
end
local function slotChanged() for _, f in ipairs(slotHandlers) do f("me", "arm_l", records[me]) end; GAME.fire("OnTick") end

GAME.fire("EveryOneMinute"); GAME.fire("OnTick")
same(onMe(), "", "no record yet: nothing happens")
records[me] = arm
slotChanged()
same(onMe(), "Half_LAH ShellArm_L ShellHand_L", "the server puts both pieces and the skin mask on")
same(#bag, 3, "and keeps them in the inventory")
sent = {}
GAME.fire("EveryOneMinute"); GAME.fire("OnTick")
same(#sent, 0, "nothing is sent while nothing changes")
clothes = { jacket }
GAME.fire("OnClientCommand", "RVFLimbs", "clothes", me, {}); GAME.fire("OnTick")
same(onMe(), "ShellHand_L", "jacket on: the arm piece and its mask come off")
same(#bag, 1, "and leave the inventory")
clothes = {}
worn.hand_l = nil
slotChanged()
same(onMe(), "Half_LAH ShellArm_L ShellHand_L", "a piece knocked off by a crossing change is put back")
same(#bag, 3, "without leaving a loose copy")
inventory:AddItem(instanceItem("RVFLimbs.Worn_ShellFoot_R"))
slotChanged()
same(#bag, 3, "a stranger's piece from a corpse is swept away")
records[me] = { slots = {}, gone = { arm_l = true } }
slotChanged()
same(onMe(), "Half_LA Over_LA StumpArm_L", "taken out again: a stump")
dead = true
records[me] = {}
slotChanged()
check(onMe() ~= "", "a dead player keeps what it wore")
dead = false
slotChanged()
same(onMe(), "", "a new life starts whole")

for _, slot in ipairs(L.SLOTS) do check(registered[slot.id] and registered[slot.id].limb.side == slot.side, slot.id .. " is a slot of RVF Body") end
same(implants["RVFLimbs.ShellArm_L"].tier, "medical", "the shell arm is medical")
for name, item in pairs(itemsMade) do
    if item.location then
        check(read(MOD .. "clothing/clothingItems/" .. item.clothing .. ".xml"):find("<m_GUID>") and read(MOD .. "fileGuidTable.xml"):find(item.clothing .. ".xml", 1, true), name .. " has its clothing file and a GUID entry")
    else
        check(implants[name], name .. " can be fitted")
    end
end
local places = {}
for id in read(MOD .. "registries.lua"):gmatch('"rvflimbs:([%w_]+)"') do places[#places + 1] = id end
same(table.concat(places, " "), table.concat(L.LOCATIONS, " ") .. " " .. table.concat(L.OUTER_LOCATIONS, " "), "every body location is registered, half first")
local fits = 0
for _ in pairs(implants) do fits = fits + 1 end
same(fits, 24, "twelve limbs, left and right")

local group = { list = {} }
function group:size() return #self.list end
function group:indexOf(id)
    for i, place in ipairs(self.list) do if place == id then return i - 1 end end
    return -1
end
function group:getOrCreateLocation(id) if self:indexOf(id) < 0 then table.insert(self.list, id) end end
function group:moveLocationToIndex(id, index) if index >= 0 and index < #self.list then table.insert(self.list, index + 1, table.remove(self.list, self:indexOf(id) + 1)) end end
BodyLocations = { getGroup = function() return group end }
ResourceLocation = { of = function(id) return id end }
ItemBodyLocation.get = function(id) return id end
for _, id in ipairs({ "shirt", "jacket" }) do group:getOrCreateLocation(id) end
dofile(MOD .. "lua/shared/NPCs/RVFLimbs_BodyLocations.lua")
group:getOrCreateLocation("latermod:sleeve")
GAME.fire("OnInitWorld")
same(table.concat(group.list, " "), "rvflimbs:" .. table.concat(L.LOCATIONS, " rvflimbs:") .. " shirt jacket latermod:sleeve rvflimbs:" .. table.concat(L.OUTER_LOCATIONS, " rvflimbs:"),
    "ours are innermost and outermost, also around a place a later mod adds")
GAME.finish()
