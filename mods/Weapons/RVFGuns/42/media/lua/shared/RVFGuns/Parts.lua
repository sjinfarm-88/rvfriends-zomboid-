local Parts = {}

local AR15_FAMILY = { "AR15", "M16A1", "M16A3", "XM177", "CAR15", "M4" }
local SCOPED_RIFLES = { "M60R", "R1022", "M336", "M1895", "SKS", "M1903" }
local SERVICE_PISTOLS = { "G17", "G22", "G21", "P226", "P89", "M11", "M5906", "M1076" }
local SHOTGUNS_WITH_CHOKES = { "M500", "PUMP20", "OU12" }

-- What the base game's gun parts also fit, as sold or commonly fitted by 1993.
Parts.fits = {
    ["Base.x2Scope"] = { AR15_FAMILY, SCOPED_RIFLES },
    ["Base.x4Scope"] = { AR15_FAMILY, SCOPED_RIFLES },
    ["Base.RedDot"] = { AR15_FAMILY, { "MK2" } },
    ["Base.Laser"] = { AR15_FAMILY, SERVICE_PISTOLS },
    ["Base.GunLight"] = { SERVICE_PISTOLS },
    ["Base.TritiumSights"] = { SERVICE_PISTOLS },
    ["Base.RecoilPad"] = { { "M336", "M1895", "SKS", "M1903", "M1GAR", "M500", "PUMP20", "OU12", "W1887", "M1897" } },
    ["Base.AmmoStraps"] = { { "M336", "M1895", "W1873", "M1903", "M500", "PUMP20", "OU12", "W1887", "M1897" } },
    ["Base.ChokeTubeFull"] = { SHOTGUNS_WITH_CHOKES },
    ["Base.ChokeTubeImproved"] = { SHOTGUNS_WITH_CHOKES },
}

-- The game's script can only replace the whole list, so what is there already, also from other mods, is written back with ours.
function Parts.mountOn(part, groups)
    local names, known = {}, {}
    local function add(name)
        if known[name] then return end
        known[name] = true
        table.insert(names, name)
    end
    local before = part:getMountOn()
    if before:size() == 0 then return nil end
    for i = 0, before:size() - 1 do add(before:get(i)) end
    for _, group in ipairs(groups) do
        for _, id in ipairs(group) do add("RVFGuns." .. id) end
    end
    return table.concat(names, ";")
end

function Parts.fitAll()
    for fullType, groups in pairs(Parts.fits) do
        local script = ScriptManager.instance:getItem(fullType)
        local part = script and instanceItem(fullType)
        local names = part and Parts.mountOn(part, groups)
        if names then script:DoParam("MountOn = " .. names) end
    end
end

Events.OnGameBoot.Add(Parts.fitAll)

return Parts
