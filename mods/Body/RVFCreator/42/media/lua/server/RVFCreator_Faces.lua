if isClient() then return end

require "RVFCreator/Kit"
require "RVFCreator/FaceKit"

local K = RVFCreator.Kit
local FK = RVFCreator.FaceKit
local Faces = {}
RVFCreator.ServerFaces = Faces

Faces.START_KEY = "RVFCreatorFaceDone"

local function refresh(player)
    if isServer() then
        sendServerCommand(player, K.MODULE, "faceUpdated", {})
    else
        player:resetModelNextFrame()
        triggerEvent("OnClothingUpdated", player)
    end
end

local function copyBlood(player, item)
    local from, to = player:getHumanVisual(), item:getVisual()
    if not from or not to then return false end
    local changed = false
    for i = 0, BloodBodyPartType.MAX:index() - 1 do
        local part = BloodBodyPartType.FromIndex(i)
        local blood, dirt = from:getBlood(part), from:getDirt(part)
        if to:getBlood(part) ~= blood or to:getDirt(part) ~= dirt then
            to:setBlood(part, blood)
            to:setDirt(part, dirt)
            changed = true
        end
    end
    return changed
end

local function sameTint(worn, tint)
    if not worn then return false end
    return math.abs(worn:getRedFloat() - tint.r) + math.abs(worn:getGreenFloat() - tint.g) + math.abs(worn:getBlueFloat() - tint.b) < 0.02
end

local function matchSkin(player, item)
    local look, visual, wanted = player:getModData()[FK.KEY], item:getVisual(), nil
    if not look or not visual then return false end
    for _, piece in ipairs(FK.pieces(look, player:isFemale(), FK.wornSkin(player:getHumanVisual()))) do
        if piece.type == item:getFullType() then wanted = piece end
    end
    if not wanted or (visual:getTextureChoice() == wanted.texture and sameTint(visual:getTint(), wanted.tint)) then return false end
    visual:setBaseTexture(wanted.texture)
    visual:setTextureChoice(wanted.texture)
    visual:setTint(ImmutableColor.new(wanted.tint.r, wanted.tint.g, wanted.tint.b, 1))
    return true
end

local function pushVisual(player, item)
    item:synchWithVisual()
    if isServer() then
        syncItemFields(player, item)
        item:syncItemFields()
        sendItemStats(item)
    end
end

local function takeOff(player)
    local inv = player:getInventory()
    for _, item in ipairs(FK.wornKitItems(player:getWornItems())) do
        player:removeWornItem(item, false)
        local container = item:getContainer() or inv
        container:Remove(item)
        if isServer() then sendRemoveItemFromContainer(container, item) end
    end
end

function Faces.wear(player, look)
    takeOff(player)
    local inv = player:getInventory()
    for _, piece in ipairs(FK.pieces(look, player:isFemale(), FK.wornSkin(player:getHumanVisual()))) do
        local item = FK.makeItem(piece)
        if item then
            copyBlood(player, item)
            inv:AddItem(item)
            if isServer() then sendAddItemToContainer(inv, item) end
            player:setWornItem(item:getBodyLocation(), item)
            if isServer() then sendClothing(player, item:getBodyLocation(), item) end
        end
    end
    player:getModData()[FK.KEY] = not FK.isEmpty(look) and look or nil
    refresh(player)
end

function Faces.start(player, look)
    local md = player:getModData()
    if md[Faces.START_KEY] or player:getHoursSurvived() > K.START_HOURS then return end
    md[Faces.START_KEY] = true
    look = FK.clean(look)
    if not FK.isEmpty(look) then Faces.wear(player, look) end
end

local function players()
    local out = {}
    local list = isServer() and getOnlinePlayers() or IsoPlayer.getPlayers()
    if not list then return out end
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        if p and p:isAlive() then table.insert(out, p) end
    end
    return out
end

local function syncBlood()
    for _, player in ipairs(players()) do
        local changed = false
        for _, item in ipairs(FK.wornKitItems(player:getWornItems())) do
            local blood, skin = copyBlood(player, item), matchSkin(player, item)
            if blood or skin then
                pushVisual(player, item)
                changed = true
            end
        end
        if changed then refresh(player) end
    end
end

local function beforeZombie(character)
    if not instanceof(character, "IsoPlayer") or not character:shouldBecomeZombieAfterDeath() then return end
    takeOff(character)
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= K.MODULE or command ~= "face" or not player or type(args) ~= "table" then return end
    if args.start then Faces.start(player, args.look) end
end)
Events.EveryOneMinute.Add(syncBlood)
Events.OnCharacterDeath.Add(beforeZombie)

return Faces
