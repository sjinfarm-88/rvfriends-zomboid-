local Parts = {}

local AR15_FAMILY = { "AR15", "M16A1", "M16A3", "XM177", "CAR15", "M4", "Base.AssaultRifle" }
local COLT_SMGS = { "M635" }
local HUNTING_RIFLES = { "M60R", "R1022", "M336", "M1895", "SKS", "M1903", "M70", "SR25", "Base.VarmintRifle", "Base.HuntingRifle",
    "Base.MSR7T_Rifle", "Base.AssaultRifle2", "Base.JS14_Rifle" }
local CARBINES = { "M1CARB", "Base.TrapperCarbine" }
local SLUG_SHOTGUNS = { "M500", "PUMP20", "Base.Shotgun", "Base.JS3T_Shotgun" }
local SCOPED_HANDGUNS = { "MK2", "PYTHON", "Base.Revolver", "Base.Revolver_Long", "Base.Pistol", "Base.Pistol2", "Base.Pistol3" }
local SERVICE_PISTOLS = { "G17", "G22", "G21", "P226", "P89", "M11", "M5906", "M1076", "HP35" }
local SHOTGUNS_WITH_CHOKES = { "M500", "PUMP20", "OU12" }

Parts.fits = {
    ["Base.x2Scope"] = { AR15_FAMILY, COLT_SMGS, HUNTING_RIFLES, CARBINES, SLUG_SHOTGUNS, SCOPED_HANDGUNS },
    ["Base.x4Scope"] = { AR15_FAMILY, COLT_SMGS, HUNTING_RIFLES, CARBINES },
    ["Base.x8Scope"] = { HUNTING_RIFLES },
    ["Base.RedDot"] = { AR15_FAMILY, COLT_SMGS, HUNTING_RIFLES, CARBINES, SLUG_SHOTGUNS, SCOPED_HANDGUNS },
    ["Base.Laser"] = { AR15_FAMILY, SERVICE_PISTOLS, { "M70", "SR25", "Base.JS14_Rifle" } },
    ["Base.GunLight"] = { SERVICE_PISTOLS },
    ["Base.TritiumSights"] = { SERVICE_PISTOLS },
    ["Base.RecoilPad"] = { { "AR15", "M16A1", "M16A3", "Base.AssaultRifle", "SKS", "M1903", "M70", "M1GAR", "M1CARB", "M60R", "R1022", "M1A1T",
        "W1887", "M1897" } },
    ["Base.AmmoStraps"] = { { "M336", "M1895", "W1873", "M1903", "M70", "M500", "PUMP20", "OU12", "SINGLE", "W1887", "M1897" } },
    ["Base.ChokeTubeFull"] = { SHOTGUNS_WITH_CHOKES },
    ["Base.ChokeTubeImproved"] = { SHOTGUNS_WITH_CHOKES },
}

-- The M24 has a rubber butt from the factory.
Parts.fitsNoMore = { ["Base.RecoilPad"] = "Base.MSR7T_Rifle" }

-- The rear glass of a sight is a model of its own, so that RVF Aim can look through it.
Parts.rearGlass = {
    ["Base.RVFGunsRearGlassColt"] = { AR15_FAMILY, COLT_SMGS },
    ["Base.RVFGunsRearGlass"] = { HUNTING_RIFLES, CARBINES, SLUG_SHOTGUNS, SCOPED_HANDGUNS },
}

function Parts.fullType(id)
    return id:find(".", 1, true) and id or "RVFGuns." .. id
end

-- The script can only replace the whole list, so what is there, also from other mods, is written back.
function Parts.mountOn(part, groups, without)
    local names, known = {}, { [without or ""] = true }
    local function add(name)
        if known[name] then return end
        known[name] = true
        table.insert(names, name)
    end
    local before = part:getMountOn()
    if before:size() == 0 then return nil end
    for i = 0, before:size() - 1 do add(before:get(i)) end
    for _, group in ipairs(groups) do
        for _, id in ipairs(group) do add(Parts.fullType(id)) end
    end
    return table.concat(names, ";")
end

function Parts.fitAll()
    for fullType, groups in pairs(Parts.fits) do
        local script = ScriptManager.instance:getItem(fullType)
        local part = script and instanceItem(fullType)
        local names = part and Parts.mountOn(part, groups, Parts.fitsNoMore[fullType])
        if names then script:DoParam("MountOn = " .. names) end
    end
end

function Parts.addModels(gun, extra)
    local list, seen, models = gun:getModelWeaponPart(), {}, {}
    for _, from in ipairs({ list, extra }) do
        for i = 0, from:size() - 1 do
            local model = from:get(i)
            if not seen[model] then table.insert(models, model) end
            seen[model] = true
        end
    end
    list:clear()
    for _, model in ipairs(models) do list:add(model) end
end

function Parts.addRearGlass()
    for holder, groups in pairs(Parts.rearGlass) do
        local glass = instanceItem(holder):getModelWeaponPart()
        for _, group in ipairs(groups) do
            for _, id in ipairs(group) do
                local gun = instanceItem(Parts.fullType(id))
                if gun and gun:getModelWeaponPart() then Parts.addModels(gun, glass) end
            end
        end
    end
end

Events.OnGameBoot.Add(Parts.fitAll)
Events.OnGameBoot.Add(Parts.addRearGlass)

return Parts
