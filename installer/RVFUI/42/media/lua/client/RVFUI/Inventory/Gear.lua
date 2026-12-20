require "ISUI/ISUI3DModel"
require "RVFUI/Core"
require "RVFUI/Inventory/Moves"

local UI = RVFUI
UI.Inventory = UI.Inventory or {}
if UI.Inventory.Gear then return end

local Gear = {}
UI.Inventory.Gear = Gear

Gear.slots = {
    { id = "head", title = "Head", column = 1,
      locations = { "FULL_SUIT_HEAD", "FULL_HAT", "HAT", "MASK_FULL", "MASK", "MASK_EYES", "EYES" } },
    { id = "body", title = "Body", column = 1,
      locations = { "FULL_SUIT", "BOILERSUIT", "JACKET_BULKY", "JACKET_HAT_BULKY", "JACKET_DOWN", "JACKET_HAT",
                    "JACKET_SUIT", "JACKET", "FULL_ROBE", "BATH_ROBE", "CUIRASS", "TORSO_EXTRA_VEST_BULLET",
                    "TORSO_EXTRA_VEST", "SWEATER_HAT", "SWEATER", "JERSEY", "FULL_TOP", "TORSO_EXTRA", "SHIRT",
                    "SHORT_SLEEVE_SHIRT", "TSHIRT", "TANK_TOP" } },
    { id = "legs", title = "Legs", column = 1,
      locations = { "PANTS_EXTRA", "PANTS", "PANTS_SKINNY", "SHORT_PANTS", "SHORTS_SHORT", "LONG_SKIRT", "SKIRT",
                    "LONG_DRESS", "DRESS" } },
    { id = "feet", title = "Feet", column = 1, locations = { "SHOES", "SOCKS" } },
    { id = "right", title = "Right hand", column = 2, held = "primary" },
    { id = "left", title = "Left hand", column = 2, held = "secondary" },
    { id = "back", title = "Back", column = 2, locations = { "BACK", "SATCHEL" } },
    { id = "waist", title = "Waist", column = 2, locations = { "FANNY_PACK_FRONT", "FANNY_PACK_BACK" } },
    { id = "belt", title = "Belt", column = 2, locations = { "WEBBING", "BELT", "BELT_EXTRA", "SHOULDER_HOLSTER" } },
}

local function location(name)
    if not ItemBodyLocation then return nil end
    local ok, value = pcall(function() return ItemBodyLocation[name] end)
    return ok and value or nil
end

function Gear.read(player)
    local worn = {}
    local list = player:getWornItems()
    for i = 0, list:size() - 1 do
        local w = list:get(i)
        table.insert(worn, { location = w:getLocation(), item = w:getItem() })
    end
    local out, layers = {}, {}
    for _, slot in ipairs(Gear.slots) do
        local list = {}
        if slot.held == "primary" then
            table.insert(list, player:getPrimaryHandItem())
        elseif slot.held == "secondary" then
            table.insert(list, player:getSecondaryHandItem())
        else
            for _, name in ipairs(slot.locations) do
                local loc = location(name)
                for _, w in ipairs(worn) do
                    if loc and w.location == loc then table.insert(list, w.item) end
                end
            end
        end
        out[slot.id] = list[1]
        layers[slot.id] = list
    end
    return out, layers
end

function Gear.hotbar(player)
    local hotbar = getPlayerHotbar and getPlayerHotbar(player:getPlayerNum())
    local list = UI.Hotbar and UI.Hotbar.slots(hotbar, player) or {}
    for _, s in ipairs(list) do
        local slot = hotbar.availableSlot[s.number]
        local title = slot and getTextOrNull and getTextOrNull("IGUI_HotbarAttachment_" .. tostring(slot.slotType))
        s.title = title or (slot and slot.name) or tostring(s.number)
    end
    return list, hotbar
end

function Gear.fitting(hotbar, index, items)
    local slot = hotbar and hotbar.availableSlot and hotbar.availableSlot[index]
    if not slot then return nil end
    for _, item in ipairs(items) do
        if item ~= hotbar.attachedItems[index] and item:getAttachmentType() and hotbar:canBeAttached(slot, item) then
            return item, slot
        end
    end
    return nil
end

function Gear.attach(hotbar, index, items)
    local item, slot = Gear.fitting(hotbar, index, items)
    if not item then return false end
    hotbar:attachItem(item, slot.def.attachments[item:getAttachmentType()], index, slot.def, true)
    return true
end

function Gear.putOn(player, items)
    for _, item in ipairs(items) do
        if not player:isEquipped(item) then
            UI.Inventory.Moves.use(player, item)
            return true
        end
    end
    return false
end

local Avatar = ISUI3DModel:derive("RVFUIAvatar")
Gear.Avatar = Avatar

function Avatar:new(owner)
    local o = ISUI3DModel.new(self, 0, 0, 10, 10)
    o.owner = owner
    return o
end

function Avatar:show(player)
    if self.shownFor == player then return end
    self.shownFor = player
    self:setState("idle")
    self:setDirection(IsoDirections.S)
    self:setIsometric(false)
    self:setCharacter(player)
end

local function relay(name)
    Avatar[name] = function(self, x, y)
        local owner = self.owner
        local ox = x + self:getAbsoluteX() - owner:getAbsoluteX()
        local oy = y + self:getAbsoluteY() - owner:getAbsoluteY()
        return owner[name](owner, ox, oy)
    end
end
for _, name in ipairs({ "onMouseDown", "onMouseUp", "onRightMouseDown", "onRightMouseUp", "onMouseDoubleClick" }) do
    relay(name)
end

function Avatar:onMouseMove(dx, dy) return self.owner:onMouseMove(dx, dy) end
function Avatar:onMouseMoveOutside(dx, dy) return true end
function Avatar:onMouseUpOutside(x, y) return true end
function Avatar:onMouseWheel(del) return self.owner:onMouseWheel(del) end

function Avatar:turn(steps)
    self:setDirection(IsoDirectionSet.rotate(self:getDirection(), steps))
end
