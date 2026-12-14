local TAG = "[RVFriendsFixes] "
local done = false

local function register()
    if done then return end
    if type(Viewpoint) ~= "table" or type(Viewpoint.ModelPacks) ~= "table"
            or type(Viewpoint.ModelPacks.register) ~= "function" then
        return
    end
    -- Viewpoint's add-on list finds a pack by scanning mod Lua for ModelPacks.register and, inside its brackets,
    -- the manifest path as a quoted string with no other call; a call shaped otherwise is listed only once it has run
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
