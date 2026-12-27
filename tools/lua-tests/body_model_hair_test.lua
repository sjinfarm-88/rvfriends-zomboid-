local G = dofile("tools/lua-tests/game.lua")
local MEDIA = "mods/Body/RVFBodyModel/42/media/"

local function read(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

local function list(items)
    return {
        size = function() return #items end,
        get = function(_, i) return items[i + 1] end,
        add = function(_, item) items[#items + 1] = item end,
        contains = function(_, item)
            for _, other in ipairs(items) do if other == item then return true end end
            return false
        end,
    }
end

local function style(name, level, tied, trims)
    local choices = list(trims or {})
    return {
        getName = function() return name end,
        getLevel = function() return level end,
        isAttachedHair = function() return tied end,
        getTrimChoices = function() return choices end,
    }
end

local xml, byName, women = read(MEDIA .. "hairStyles/hairStyles.xml"), {}, {}
for part in xml:gmatch("<female>(.-)</female>") do
    local name, trims, under = part:match("<name>(.-)</name>"), {}, {}
    for trim in part:gmatch("<trimChoices>(.-)</trimChoices>") do trims[#trims + 1] = trim end
    for category, other in part:gmatch('category="(.-)" style="(.-)"') do under[category] = other end
    byName[name] = { level = tonumber(part:match("<level>(%d)</level>")), under = under, texture = part:match("<texture>(.-)</texture>"),
        model = part:match("<model>(.-)</model>"), hidden = part:find("<noChoose>true</noChoose>", 1, true) ~= nil }
    women[#women + 1] = style(name, byName[name].level, part:find("<attachedHair>true</attachedHair>", 1, true) ~= nil, trims)
end

local names, swings = read(MEDIA .. "lua/shared/Translate/EN/IG_UI.json"), read(MEDIA .. "RVFBodyModel/swing.txt")
local java = read("mods/Body/RVFBodyModel/42/src/rvfbodymodel/Hair.java")
local wrong = {}
for name, s in pairs(byName) do
    local short = name:gsub("^RVFHair_", "")
    if not s.hidden then wrong[#wrong + 1] = name .. " would show on zombies" end
    if s.model ~= "Skinned\\RVFHair\\" .. name then wrong[#wrong + 1] = name .. " has another mesh" end
    if s.level > 0 and not names:find('"IGUI_Hair_' .. name .. '"', 1, true) then wrong[#wrong + 1] = name .. " has no name in the menu" end
    if not java:find('"' .. short .. " %w+\"") then wrong[#wrong + 1] = name .. " has no style for the game's body" end
    for _, category in ipairs({ "default", "Group01", "Group02", "Group04", "Group05" }) do
        if not byName[s.under[category]] then wrong[#wrong + 1] = name .. " has nothing for hats of the kind " .. category end
    end
end
for name in swings:gmatch("\n(RVFHair_%w+)") do
    if not byName[name] then wrong[#wrong + 1] = name .. " swings but is no style" end
end
G.same(table.concat(wrong, ", "), "", "hair: every style has its mesh, name, hat version and a style for the game's body")

local GAME = { style("Long2", 3, false, { "Long" }), style("PonyTail", 3, true), style("Bob", 2, false, { "Rachel" }), style("Bald", 0, false) }
for _, s in ipairs(GAME) do women[#women + 1] = s end
local all = list(women)
function getHairStylesInstance() return { getAllFemaleStyles = function() return all end, getAllMaleStyles = function() return list({}) end } end

local menu
function getPlayerContextMenu() return menu end
ISCharacterScreen = {}
function ISCharacterScreen:hairMenu()
    menu = { options = {}, removeOptionByName = function(m, name)
        for i, option in ipairs(m.options) do
            if option.name == name then return table.remove(m.options, i) end
        end
    end }
    for _, s in ipairs(women) do
        if s:isAttachedHair() then table.insert(menu.options, { name = "tie " .. s:getName(), param1 = s:getName() }) end
        if s:getName() == self.hair then
            for i = 0, s:getTrimChoices():size() - 1 do
                local cut = s:getTrimChoices():get(i)
                table.insert(menu.options, { name = "cut " .. cut, param1 = cut })
            end
        end
    end
end
RVFBodyModel = { BODIES_FOR_HEADS = { F_ElfSlender = true }, bodyFor = function(player) return player.body end }
function require() end
dofile(MEDIA .. "lua/shared/RVFBodyModel/HairStyles.lua")
dofile(MEDIA .. "lua/client/RVFBodyModel/HairMenu.lua")

local function offered(body, hair)
    local screen = { hair = hair, char = { body = body, isFemale = function() return true end, getPlayerNum = function() return 0 end } }
    ISCharacterScreen.hairMenu(screen)
    local out, own = {}, 0
    for _, option in ipairs(menu.options) do
        out[option.name] = (out[option.name] or 0) + 1
        if RVFBodyModel.isOwnHair(option.param1) then own = own + 1 end
    end
    return out, own
end

local options = offered("F_ElfSlender", "Long2")
G.check(options["tie RVFHair_Plait"] and options["tie RVFHair_Tail"] and options["tie PonyTail"], "hair: long hair can be tied in our styles and the game's")
G.check(options["cut RVFHair_Loose"] and options["cut RVFHair_Short"] and options["cut Long"], "hair: and cut into both of our cuts")
options = offered("F_ElfSlender", "Long2")
G.same(options["cut RVFHair_Loose"], 1, "hair: opened again, nothing stands there twice")
options = offered("F_ElfSlender", "Bob")
G.check(not options["cut RVFHair_Loose"] and options["cut RVFHair_Short"], "hair: chin-long hair can only be cut short")
options = offered("F_ElfSlender", "RVFHair_Loose")
G.check(options["cut Long2"] and options["cut RVFHair_Short"] and not options["cut RVFHair_Loose"], "hair: ours can be cut into the game's styles again")
local _, own = offered(nil, "Long2")
G.same(own, 0, "hair: with the game's body only the game's styles are offered")
_, own = offered("F_Slim", "Long2")
G.same(own, 0, "hair: nor with a body that has none of our heads yet")

local chosen = RVFBodyModel.ownHair(true)
G.same(#chosen, 8, "hair: the creator gets eight styles, none of the hat versions")
G.same(#RVFBodyModel.ownHair(false), 0, "hair: and none for men yet")

G.finish()
