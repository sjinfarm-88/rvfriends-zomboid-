-- Viewpoint - Interface: Plus sends the Health key to the game's character window (restyled by NeatUI
-- Character Info); this sends the Skills key and the side rail's Skills icon there too.
local function patch()
    local VPUI = rawget(_G, "ViewpointUI")
    local Legacy = VPUI and VPUI.Legacy
    local Hub = VPUI and VPUI.Hub
    local VPScreen = VPUI and VPUI.UI and VPUI.UI.VPScreen
    if not (Legacy and Hub and VPScreen and Legacy.neatWindowsPatched) then return end
    if Legacy.rvfNeatSkillsPatched or not getActivatedMods():contains("NeatUI_CharacterInfo") then return end
    Legacy.rvfNeatSkillsPatched = true

    local function toggleSkills()
        local player = VPUI.Util.player()
        local panel = player and getPlayerInfoPanel(player:getPlayerNum())
        if not panel then return end
        if Hub.isOpen() then Hub.close() end
        Legacy.openWindow(function() panel:toggleView(xpSystemText.skills) end)
    end

    local baseOpen = Hub.open
    function Hub.open(id, args)
        if id ~= "skills" then return baseOpen(id, args) end
        local ok, err = pcall(toggleSkills)
        if not ok then print("[RVFriendsFixes] opening the skills window failed: " .. tostring(err)) end
    end

    local baseSwitchTo = VPScreen.switchTo
    function VPScreen:switchTo(id, args)
        if id ~= "skills" then return baseSwitchTo(self, id, args) end
        local ok, err = pcall(toggleSkills)
        if not ok then print("[RVFriendsFixes] opening the skills window failed: " .. tostring(err)) end
        return true
    end

    print("[RVFriendsFixes] Skills key opens the NeatUI character window")
end

Events.OnGameStart.Add(patch)
