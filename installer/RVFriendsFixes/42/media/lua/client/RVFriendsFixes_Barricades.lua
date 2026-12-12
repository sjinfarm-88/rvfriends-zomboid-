-- RVFriends Fixes, part 1: barricades in Project Viewpoint.
--
-- The game picks a barricade's sprite from its side and material (IsoBarricade.chooseSprite):
--   welded sheet  constructedobjects_01_24 (W) 25 (N) 28 (E) 29 (S), +2 when badly damaged
--   metal bars    constructedobjects_01_55 (W) 53 (N) 52 (E) 54 (S)
--   planks        carpentry_01_0..15 (side and how many planks)
-- Viewpoint draws a model for a sprite when a model pack binds that sprite. The pack in this mod
-- (media/rvf_barricades_3d) binds all 28 of them to pieces that sit just in front of the window or
-- door trim on the barricaded side. The call below is written out in full on purpose: Viewpoint's
-- add-on list finds packs by reading mod Lua for exactly this call, and lists this one as
-- "legacy.RVFriendsFixes". It must stay above the 6282 3D models pack in that list, whose binds for
-- sprites 24 to 27 put the sheet about a tile away from the window.
-- Without Viewpoint this file does nothing.
local TAG = "[RVFriendsFixes] "
local done = false

local function register()
    if done then return end
    if type(Viewpoint) ~= "table" or type(Viewpoint.ModelPacks) ~= "table"
            or type(Viewpoint.ModelPacks.register) ~= "function" then
        return
    end
    local ok, res = pcall(function()
        return Viewpoint.ModelPacks.register("RVFriendsFixes", "media/rvf_barricades_3d/package.properties")
    end)
    if ok and res then
        done = true
        print(TAG .. "3D barricade pack handed to Viewpoint (media/rvf_barricades_3d/package.properties)")
    elseif ok then
        print(TAG .. "Viewpoint did not take the 3D barricade pack (see the [Viewpoint] model pack line above)")
    else
        print(TAG .. "3D barricade pack could not be registered: " .. tostring(res))
    end
end

register()
Events.OnGameBoot.Add(register)
Events.OnGameStart.Add(register)
