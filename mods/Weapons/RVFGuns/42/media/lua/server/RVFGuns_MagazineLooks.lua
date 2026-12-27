if isClient() then return end

local Gun = require("RVFGuns/Gun")
local MagazineLook = require("RVFGuns/MagazineLook")
require("TimedActions/ISInsertMagazine")
require("TimedActions/ISEjectMagazine")
require("TimedActions/ISLoadBulletsInMagazine")
require("TimedActions/ISUnloadBulletsFromMagazine")

local function tell(player, magazine, index)
    if index and isServer() then
        sendServerCommand(player, "RVFGuns", "magazine", { player = player:getOnlineID(), item = magazine:getID(), index = index })
    end
end

local function after(action, method, react)
    local original = action[method]
    action[method] = function(self, ...)
        local result = original and original(self, ...)
        react(self)
        return result
    end
end

local function newest(inventory, fullType)
    local items = inventory:getItems()
    for i = items:size() - 1, 0, -1 do
        if items:get(i):getFullType() == fullType then return items:get(i) end
    end
end

after(ISInsertMagazine, isServer() and "serverStart" or "start", function(self)
    if self.gun and self.magazine and Gun.info(self.gun) and MagazineLook.isOurs(self.magazine) then
        MagazineLook.remember(self.gun, self.magazine)
    end
end)

after(ISEjectMagazine, "complete", function(self)
    if not Gun.info(self.gun) or self.gun:isContainsClip() then return end
    local magazine = newest(self.character:getInventory(), self.gun:getMagazineType())
    if not magazine or not MagazineLook.isOurs(magazine) then return end
    tell(self.character, magazine, MagazineLook.show(magazine, MagazineLook.inGun(self.gun)))
    MagazineLook.keep(magazine)
    MagazineLook.forget(self.gun)
end)

local function refresh(self)
    if self.magazine and MagazineLook.isOurs(self.magazine) then
        MagazineLook.keep(self.magazine)
        tell(self.character, self.magazine, MagazineLook.refresh(self.magazine))
    end
end

for _, action in ipairs({ ISLoadBulletsInMagazine, ISUnloadBulletsFromMagazine }) do
    after(action, "complete", refresh)
    after(action, isServer() and "serverStop" or "stop", refresh)
end
