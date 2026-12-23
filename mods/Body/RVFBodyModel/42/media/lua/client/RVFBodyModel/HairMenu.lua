require "XpSystem/ISUI/ISCharacterScreen"
require "RVFBodyModel/HairStyles"
require "RVFBodyModel/Client"

local M = RVFBodyModel
local gameMenu = ISCharacterScreen.hairMenu

function ISCharacterScreen:hairMenu(button)
    local player = self.char
    local fits = M.fitsOwnHair(M.bodyFor(player))
    if fits then M.offerOwnCuts(player:isFemale()) end
    gameMenu(self, button)
    if fits then return end
    local menu = getPlayerContextMenu(player:getPlayerNum())
    for i = #menu.options, 1, -1 do
        local option = menu.options[i]
        if M.isOwnHair(option.param1) then menu:removeOptionByName(option.name) end
    end
end
