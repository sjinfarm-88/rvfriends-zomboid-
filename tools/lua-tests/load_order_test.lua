local G = dofile("tools/lua-tests/game.lua")

local at, n = {}, 0
for id in io.open("installer/playset-mods.txt"):read("*a"):gmatch("[^;%s]+") do
    n = n + 1
    at[id] = n
end
-- The game loads Lua mod by mod in list order: a file sees what the mods above its own have set
for _, id in ipairs({ "SWMG", "Fletcher", "LetMeDrive", "damnlib", "VanillaFoodsExpanded", "ViewpointUI_InventoryPlus" }) do
    G.check(at[id] ~= nil and at[id] < at.RVFriendsFixes, id .. " is above RVFriendsFixes on the setup's mod list")
end

-- Script files of all mods load sorted by lower-case path; MZInteriors has the van in MZInteriorsLids_models.txt
local SCRIPTS = "installer/RVFriendsFixes/42/media/scripts/"
local van
local names = io.popen("ls " .. SCRIPTS)
for name in names:lines() do
    for line in io.lines(SCRIPTS .. name) do
        if line:find("model MZL_fhq92EconolinePanel_Body", 1, true) then van = name end
    end
end
names:close()
G.check(van ~= nil and van:lower() > "mzinteriorslids_models.txt",
    "the van's models are in a script file that loads after MZInteriors' own (" .. tostring(van) .. ")")

G.finish()
