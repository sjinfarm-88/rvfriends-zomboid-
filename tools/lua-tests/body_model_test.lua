local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Body/RVFBodyModel/42/media/lua/"

local HOOD = { id = "rvfbody:cloakhood" }
local DRAWN, PHOTO = { id = "rvfcreator:facebase" }, { id = "SPNCC:Face" }
local registered = { ["rvfbody:cloakhood"] = HOOD, ["rvfcreator:facebase"] = DRAWN, ["SPNCC:Face"] = PHOTO }
ItemBodyLocation = { HAT = { id = "base:hat" }, get = function(id) return registered[id] end }
CharacterStat = { PANIC = "panic", UNHAPPINESS = "unhappiness", ENDURANCE = "endurance" }
function getGameTime() return { getWorldAgeHours = function() return 0 end } end

local function wornItems(worn)
    local list = {}
    for _, item in pairs(worn) do table.insert(list, { getClothingItem = function() return item.clothing end }) end
    return { size = function() return #list end, getItemByIndex = function(_, i) return list[i + 1] end }
end

local function player(name, worn, hair, male)
    local stats = { panic = 0, unhappiness = 0, endurance = 1 }
    return {
        isFemale = function() return not male end,
        getHumanVisual = function() return { getHairModel = function() return hair end } end,
        getUsername = function() return name end,
        getWornItem = function(_, loc) return worn[loc] end,
        getWornItems = function() return wornItems(worn) end,
        getStats = function() return { get = function(_, stat) return stats[stat] end } end,
    }
end

dofile(ROOT .. "shared/RVFBodyModel/Choice.lua")
dofile(ROOT .. "shared/RVFBodyModel/Heads.lua")
dofile(ROOT .. "server/RVFBodyModel/Ears.lua")
local M = RVFBodyModel
local worn = {}
G.same(M.earPoseFor(player("bare", worn)), "Neutral", "ears: a bare head follows the mood")
worn[HOOD] = { "hood" }
G.same(M.earPoseFor(player("hooded", worn)), "Tucked", "ears: RVF Body's raised elven hood tucks them")
worn[HOOD] = nil
worn[ItemBodyLocation.HAT] = { "hat" }
G.same(M.earPoseFor(player("hatted", worn)), "Tucked", "ears: a hat still tucks them")
local MASK = { id = "base:mask" }
local function mask(coversHair) return { [MASK] = { clothing = { isHat = function() return coversHair end } } } end
G.same(M.earPoseFor(player("balaclava", mask(true))), "Tucked", "ears: a balaclava in the mask slot tucks them")
G.same(M.earPoseFor(player("dustMask", mask(false))), "Neutral", "ears: a dust mask leaves them out")
G.same(M.earPoseFor(player("braids", mask(false), "Braids")), "Tucked", "ears: hair that hides them on the game's woman lays them flat")
G.same(M.earPoseFor(player("ponytail", mask(false), "PonyTail")), "Neutral", "ears: a ponytail leaves them out")
G.same(M.earPoseFor(player("hisBraids", mask(false), "Braids", true)), "Neutral", "ears: the men's styles of the same name are not in the list")

local allSlots = registered
registered = {}
dofile(ROOT .. "server/RVFBodyModel/Ears.lua")
G.same(M.earPoseFor(player("noBody", { [HOOD] = { "hood" } })), "Neutral", "ears: without RVF Body's hood slot nothing breaks")
G.same(M.hasPaintedFace(player("noFaces", { [PHOTO] = { "face" } })), false, "heads: without the face mods' slots nothing breaks")
registered = allSlots
dofile(ROOT .. "server/RVFBodyModel/Ears.lua")

dofile(ROOT .. "client/RVFBodyModel/Client.lua")
RVFBody = nil
G.same(M.heightRange("highelf").max, 110, "heights: without RVF Body the built-in ranges are used")
RVFBody = { heightRange = function() return { min = 90, max = 99, default = 95 } end }
G.same(M.heightRange("highelf").max, 99, "heights: RVF Body's ranges win when it answers")
RVFBody = { heightRange = function() return nil end }
G.same(M.heightRange("woodelf").max, 101, "heights: no answer from RVF Body falls back")

local records = {}
RVFBody = { key = function(name) return name end, heritages = { highelf = { elven = true }, woodelf = { elven = true } },
    Client = { lookOf = function(p) return records[p:getUsername()].look end, get = function(p) return records[p:getUsername()] end } }
ModData = { get = function(key) return records[key] end }
function RVFBodyModel_isKnown(id) return id == "M_Heavy" end
local function elf(name, look)
    records[name] = { heritage = "highelf", look = look }
    return { getUsername = function() return name end, isFemale = function() return false end }
end
local onHeavy, onGame, noPick, oldPick = elf("a", { body = "M_Heavy" }), elf("b", { body = "game" }), elf("c", nil), elf("d", { body = "M_Gone" })
SandboxVars = { RVFBodyModel = { EveryoneAverage = false } }
G.same(M.bodyFor(onHeavy), "M_Heavy", "body: the picked build is worn")
G.same(M.earSetFor(onHeavy), "HighElf", "ears: an elf on our body gets elf ears")
G.same(M.bodyFor(onGame), nil, "body: picking the game's body keeps it")
G.same(M.earSetFor(onGame), nil, "ears: none on the game's body, they are made for our head")
G.same(M.bodyFor(noPick), nil, "body: no pick and the sandbox option off keeps the game's body")
G.same(M.earSetFor(noPick), nil, "ears: none without our body")
G.same(M.bodyFor(oldPick), "M_ElfSlender", "body: a build we no longer have falls back to the elf build")
SandboxVars.RVFBodyModel.EveryoneAverage = true
G.same(M.bodyFor(noPick), "M_ElfSlender", "body: the sandbox option gives elves the elf build")
G.same(M.earSetFor(noPick), "HighElf", "ears: and their ears")
G.same(M.bodyFor(onGame), nil, "body: the game's body stays picked with the sandbox option on")

local known = RVFBodyModel_isKnown
function RVFBodyModel_isKnown(id) return id == "F_Heavy" or id == "F_ElfSlender" or id == "M_ElfSlender" end
G.same(M.headFor({ body = "F_ElfSlender" }, "highelf", true), "F_HighElf", "heads: a high elf woman gets hers without picking")
G.same(M.headFor({ body = "F_ElfSlender" }, "woodelf", true), "F_WoodElf", "heads: so does a wood elf")
G.same(M.headFor({ body = "F_ElfSlender" }, "human", true), "F_Ruth", "heads: a human never gets pointed ears")
G.same(M.headFor({ body = "F_ElfSlender", head = "F_Joon" }, "human", true), "F_Joon", "heads: a picked head stays")
G.same(M.headFor({ body = "F_ElfSlender", head = "F_Joon" }, "highelf", true), "F_HighElf", "heads: an elf keeps pointed ears")
G.same(M.headFor({ body = "F_ElfSlender", head = "F_Gone" }, "highelf", true), "F_HighElf", "heads: a head we no longer have falls back")
G.same(M.headFor({ body = "game", head = "F_HighElf" }, "highelf", true), nil, "heads: none on the game's body")
G.same(M.headFor({ body = "M_ElfSlender", head = "F_HighElf" }, "highelf", false), "M_HighElf", "heads: a man can't wear a woman's")
G.same(M.headFor({ body = "M_ElfSlender" }, "darkelf", false), "M_DarkElf", "heads: a dark elf gets his")
G.same(M.headFor({ body = "M_ElfSlender" }, "human", false), "M_Cole", "heads: a human man gets a human head")
function getText(key) return key end
G.same(#M.heads("F", "highelf"), 2, "heads: the creator sees both elven women")
G.same(M.heads("F", "highelf")[1].default, true, "heads: the usual one is marked")
G.same(M.heads("F", "woodelf")[1].default, false, "heads: and only that one")
G.same(#M.heads("F", "human"), 3, "heads: a human woman has three")
G.same(#M.heads("F", "human", "F_ElfSlender"), 3, "heads: a build picked but not saved counts")
G.same(#M.heads("M", "highelf"), 2, "heads: the creator sees both elven men")
G.same(#M.heads("M", "human"), 3, "heads: a human man has three")

local function dressed(name, look, heritage)
    records[name] = { heritage = heritage or "highelf", look = look }
    local shown, tone, hats = {}, 1, {}
    local function indexOf(id)
        for i, v in ipairs(shown) do if v.id == id then return i end end
    end
    local human = {
        getSkinTextureIndex = function() return tone end,
        getHairModel = function(self) return self.hair end,
        getBodyVisuals = function() return { size = function() return #shown end, get = function(_, i) return shown[i + 1] end } end,
        addBodyVisualFromItemType = function(_, id)
            local v = { id = id, getItemType = function(v) return v.id end, getTextureChoice = function(v) return v.choice end,
                setTextureChoice = function(v, n) v.choice = n end, getAlternateModelName = function(v) return v.text end,
                setAlternateModelName = function(v, text) v.text = text end }
            shown[#shown + 1] = v
            return v
        end,
        removeBodyVisualFromItemType = function(_, id) table.remove(shown, indexOf(id)) end,
    }
    local p = player(name, hats)
    p.redrawn = 0
    p.isDead = function() return false end
    p.isFemale = function() return true end
    p.getHumanVisual = function() return human end
    p.resetModelNextFrame = function(self) self.redrawn = self.redrawn + 1 end
    return p, shown, human, function(n) tone = n end, hats
end
local function ids(shown)
    local out = {}
    for _, v in ipairs(shown) do
        if v.id ~= M.BODY_ITEM then out[#out + 1] = v.id .. ":" .. tostring(v.choice) end
    end
    return table.concat(out, " ")
end
local function mark(shown)
    local found = {}
    for _, v in ipairs(shown) do
        if v.id == M.BODY_ITEM then found[#found + 1] = tostring(v.text) end
    end
    return table.concat(found, " ")
end
function isServer() return false end
local she, shown, visual, setTone, hats = dressed("she", { body = "F_ElfSlender" })
visual:addBodyVisualFromItemType("Base.F_Hair_Stubble")
visual:addBodyVisualFromItemType("RVFBodyModel.Ears_F_HighElf_Neutral"):setTextureChoice(1)
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:1", "heads: the head replaces the ear pieces and leaves other things alone")
M.applyPieces(she)
G.same(she.redrawn, 1, "heads: nothing changed, nothing is redrawn")
G.same(mark(shown), "F_ElfSlender/106", "the dead: she carries her body and height for later")
records.she.look.height = 109
M.applyPieces(she)
G.same(mark(shown), "F_ElfSlender/109", "the dead: a new height is noted")
records.she.look.height = 250
M.applyPieces(she)
G.same(mark(shown), "F_ElfSlender/110", "the dead: never more than her people grow")
records.she.look.height = nil
M.applyPieces(she)
she.redrawn = 1
setTone(3)
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:3", "heads: a new skin tone reaches the head")
hats[ItemBodyLocation.HAT] = { "hat" }
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf_Tucked:3", "heads: under a hat the ears lie back")
hats[ItemBodyLocation.HAT] = nil
visual.hair = "Grungey"
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf_Tucked:3", "heads: hair over the ears lays them back too")
visual.hair = nil
local wasClient, sent = isClient, 0
function isClient() return false end
M.refreshPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:3", "heads: a changed cut or hat shows within a second, alone")
function isClient() return true end
function sendClientCommand(player, module, command) sent = sent + 1; G.fire("OnClientCommand", module, command, player) end
hats[ItemBodyLocation.HAT] = { "hat" }
M.refreshPieces(she)
M.refreshPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf_Tucked:3", "heads: and online, where the server lays the ears back")
G.same(sent, 1, "heads: the server is asked once per change")
hats[ItemBodyLocation.HAT] = nil
isClient, sendClientCommand = wasClient, nil
visual.hair = "Grungey"
M.applyPieces(she)
M.previewHead(visual, { body = "F_ElfSlender" }, "highelf", true)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf_Tucked:3", "heads: also on the creator's figure")
visual.hair = nil
local function face(id) return { getFullType = function() return id end } end
hats[DRAWN] = face("RVFCreator.RVFFace_Base_F")
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Ears_F_HighElf_Neutral:3", "heads: a drawn face the player chose stays, on the body's own head")
records.she.look.head = "F_WoodElf"
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_WoodElf:3", "heads: a head picked by hand goes over a drawn face")
records.she.look.head = nil
hats[DRAWN] = nil
hats[PHOTO] = face("SPNCC.SomeFace")
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Ears_F_HighElf_Neutral:3", "heads: another mod's face stays too")
hats[PHOTO] = face("SPNCC.DefaultFace")
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:3", "heads: that mod's default face is no choice")
hats[PHOTO] = nil
G.same(M.previewHead(visual, { body = "F_ElfSlender" }, "highelf", true, true), false, "heads: the creator's figure keeps a drawn face too")
G.same(M.previewHead(visual, { body = "F_ElfSlender", head = "F_WoodElf" }, "highelf", true), true, "heads: the creator's figure shows the picked head")
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_WoodElf:3", "heads: and only that one")
G.same(M.previewHead(visual, { body = "game" }, "highelf", true), false, "heads: on the game's body the figure needs the creator's own ears")
local painted = M.TONE_COLOURS
M.TONE_COLOURS = {}
records.she.look.skin = "DarkElfAsh"
M.applyPieces(she)
G.same(ids(shown) .. " " .. mark(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:3 F_ElfSlender/106", "tones: one that isn't painted yet falls back to the game's skin")
G.same(M.toneColour("DarkElfAsh"), nil, "tones: and has no colour to match")
G.same(M.wornTone(visual), nil, "tones: nor is it worn")
M.TONE_COLOURS = { DarkElfAsh = { 158, 149, 162 }, HighElfMoon = { 248, 213, 198 } }
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:13", "tones: an elven tone reaches the head")
G.same(mark(shown), "F_ElfSlender/106/DarkElfAsh", "tones: and the body, also after death")
G.same(M.wornTone(visual), "DarkElfAsh", "tones: others can ask which one is worn")
G.same(table.concat({ M.toneColour("DarkElfAsh") }, " "), "158 149 162", "tones: and for its colour at the neck")
M.previewHead(visual, { body = "F_ElfSlender", skin = "HighElfMoon" }, "highelf", true)
G.same(ids(shown) .. " " .. mark(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:5 F_ElfSlender/106/HighElfMoon", "tones: the creator's figure shows them too")
G.same(M.markFor({ look = { body = "F_ElfSlender", skin = "DarkElfAsh" }, heritage = "human" }, true), "F_ElfSlender/100", "tones: a human has none of them")
G.same(M.markFor({ look = { body = "F_ElfSlender", skin = "Skin02" }, heritage = "highelf" }, true), "F_ElfSlender/106", "tones: the game's own skins need no note")
M.TONE_COLOURS = painted
local MOD = "mods/Body/RVFBodyModel/42/media/"
for id in pairs(painted) do G.same(table.concat(M.ELVEN_TONES, " "):find(id, 1, true) ~= nil, true, "tones: " .. id .. " is one of the elven tones") end
for _, head in ipairs(M.HEADS) do
    for _, ears in ipairs({ "", "_Tucked" }) do
        local pictures, want = {}, {}
        for name in io.open(MOD .. "clothing/clothingItems/RVFBodyModel_Head_" .. head.id .. ears .. ".xml"):read("*a"):gmatch("<textureChoices>Body\\(.-)</textureChoices>") do pictures[#pictures + 1] = name end
        for i = 1, 5 do want[i] = "RVFHead_" .. head.id .. "_" .. i end
        for _, id in ipairs(head.pointed and M.ELVEN_TONES or {}) do want[#want + 1] = "RVFHead_" .. head.id .. "_" .. id end
        G.same(table.concat(pictures, " "), table.concat(want, " "), "tones: the pictures of " .. head.id .. ears .. " stand in the order of the tones")
        for _, name in ipairs(want) do G.same(io.open(MOD .. "textures/Body/" .. name .. ".png", "rb") ~= nil, true, "tones: " .. name .. ".png is there") end
    end
end
for _, sex in ipairs({ "F", "M" }) do
    local want = {}
    for i = 1, 5 do want[i] = "RVF_" .. sex .. "_Ears_" .. i end
    for _, id in ipairs(M.ELVEN_TONES) do want[#want + 1] = "RVF_" .. sex .. "_Ears_" .. id end
    for _, set in ipairs({ "HighElf", "WoodElf", "DarkElf", "HalfElf" }) do
        for _, pose in ipairs({ "Neutral", "Droop", "Perk", "Tucked" }) do
            local pictures = {}
            for name in io.open(MOD .. "clothing/clothingItems/RVFBodyModel_Ears_" .. sex .. "_" .. set .. "_" .. pose .. ".xml"):read("*a"):gmatch("<textureChoices>Body\\(.-)</textureChoices>") do pictures[#pictures + 1] = name end
            G.same(table.concat(pictures, " "), table.concat(want, " "), "tones: the pictures of the " .. sex .. " " .. set .. " " .. pose .. " ears stand in the order of the tones")
        end
    end
    for _, name in ipairs({ "RVF_" .. sex .. "_Ears", unpack(want) }) do G.same(io.open(MOD .. "textures/Body/" .. name .. ".png", "rb") ~= nil, true, "tones: " .. name .. ".png is there") end
end
for body in pairs(M.BODIES_FOR_HEADS) do
    for _, file in ipairs({ "RVFBodyModel/heads/" .. body .. ".bin", "RVFBodyModel/ears/" .. body .. ".bin", "RVFBodyModel/conform/" .. body .. ".bin", "textures/Body/RVF_" .. body .. ".png" }) do
        G.same(io.open(MOD .. file, "rb") ~= nil, true, "heads: " .. file .. " is there")
    end
end
records.she.look.body = "F_Heavy"
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Head_F_HighElf:13", "heads: every woman's build wears them")
M.BODIES_FOR_HEADS.F_Heavy = nil
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil RVFBodyModel.Ears_F_HighElf_Neutral:13", "heads: on a build without a separate head the ear pieces come back, in her elven tone")
records.she.look.body = "game"
M.applyPieces(she)
G.same(ids(shown), "Base.F_Hair_Stubble:nil", "heads: the game's body wears neither")
G.same(mark(shown), "", "the dead: whoever has the game's body carries no note")
G.same(M.markFor(nil, false), "M_Average/100", "the dead: with a new body for everyone the plain one is noted")
SandboxVars.RVFBodyModel.EveryoneAverage = false
G.same(M.markFor(nil, true), nil, "the dead: no record, no note")
SandboxVars.RVFBodyModel.EveryoneAverage = true
RVFBodyModel_isKnown = known

local core = io.open("mods/Body/RVFBody/42/media/lua/shared/RVFBody/Core.lua"):read("*a")
local theirs = loadstring("return " .. core:match("B%.HEIGHTS = (%b{})"))()
local elven = {}
for _, tone in ipairs(loadstring("return " .. core:match("B%.SKIN_TONES = (%b{})"))()) do
    if not tone.game then elven[#elven + 1] = tone.id end
end
G.same(table.concat(M.ELVEN_TONES, " "), table.concat(elven, " "), "tones: the same elven ones as in RVF Body")
for id, range in pairs(theirs) do
    local ours = M.HEIGHTS[id]
    G.same(ours and (ours.min .. "/" .. ours.max .. "/" .. ours.default), range.min .. "/" .. range.max .. "/" .. range.default,
        "heights: built-in " .. id .. " range matches RVF Body's")
end

local swung, picked, item = {}, nil, { labels = {} }
function item:addItem(label, isStandard)
    self.labels[#self.labels + 1] = label
    if isStandard then picked = #self.labels end
end
function item:getValue() return picked end
local page = { addComboBox = function() return item end, getOption = function(_, id) return id == "swing" and item or nil end }
PZAPI = { ModOptions = { create = function() return page end, getOptions = function(_, id) return id == "RVFBodyModel" and page or nil end } }
RVFBodyModel_swing = function(word) swung[#swung + 1] = word end
local atStart
local keptEvents, keptText = Events, getText
Events = { OnMainMenuEnter = { Add = function() end }, OnGameStart = { Add = function(fn) atStart = fn end } }
function getText(key) return key end
dofile(ROOT .. "client/RVFBodyModel/Options.lua")
G.same(#item.labels, 4, "swing: four settings to pick from")
atStart()
picked = 1
page.apply()
picked = 4
page.apply()
picked = nil
page.apply()
G.same(table.concat(swung, " "), "calm off lively calm", "swing: calm until the player picks another")
PZAPI, RVFBodyModel_swing, Events, getText = nil, nil, keptEvents, keptText

G.finish()
