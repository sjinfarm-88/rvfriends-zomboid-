local Utils = {}

function Utils.AddWeaponsToMountOn(part, guns)
    local script = getScriptManager():getItem(part)
    if not script then return end
    local mounts = instanceItem(part):getMountOn()
    local list = {}
    for i = 0, mounts:size() - 1 do list[#list + 1] = mounts:get(i) end
    for _, gun in ipairs(guns) do
        if not mounts:contains(gun) then list[#list + 1] = gun end
    end
    script:DoParam("MountOn = " .. table.concat(list, "; "))
end

function Utils.AddToModelWeaponPart(gun, part)
    local script = getScriptManager():getItem(gun)
    if script then script:DoParam("ModelWeaponPart = " .. table.concat(part, " ")) end
end

return Utils
