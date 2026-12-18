local TAG = "[RVFriendsFixes] "
local done = false

local function register()
    if done then return end
    if type(Viewpoint) ~= "table" or type(Viewpoint.ModelPacks) ~= "table"
            or type(Viewpoint.ModelPacks.register) ~= "function" then
        return
    end
    local ok, res = pcall(function()
        return Viewpoint.ModelPacks.register("RVFriendsFixes", "media/rvf_metal_furniture_3d/package.properties")
    end)
    if ok and res then
        done = true
        print(TAG .. "3D metal furniture pack handed to Viewpoint (media/rvf_metal_furniture_3d/package.properties)")
    elseif ok then
        print(TAG .. "Viewpoint did not take the 3D metal furniture pack (see the [Viewpoint] model pack line above)")
    else
        print(TAG .. "3D metal furniture pack could not be registered: " .. tostring(res))
    end
end

register()
Events.OnGameBoot.Add(register)
Events.OnGameStart.Add(register)
