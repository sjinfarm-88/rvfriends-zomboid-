local done = false

local function register()
    if done or type(Viewpoint) ~= "table" or not Viewpoint.ModelPacks then return end
    local ok, taken = pcall(function()
        return Viewpoint.ModelPacks.register("RVFRoadworthy", "media/rvf_roadworthy_3d/package.properties")
    end)
    done = ok and taken == true
    print("[RVFRoadworthy] diesel pumps in 3D: " .. (done and "handed to Viewpoint" or "not taken, " .. tostring(taken)))
end

register()
Events.OnGameBoot.Add(register)
Events.OnGameStart.Add(register)
