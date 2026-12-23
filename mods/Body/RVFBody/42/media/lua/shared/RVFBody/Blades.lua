require "RVFBody/Forge"

local B = RVFBody

B.BLADE_STARS = { Longsword = 9, Shortsword = 7, Dagger = 5, Glaive = 6 }
B.BLADE_LIGHT = { [""] = { 0.30, 0.65, 1.0 }, Wood = { 0.35, 1.0, 0.35 }, Dark = { 0.60, 0.35, 1.0 } }
B.BLADE_FULL_AT = 4

local blades = {}
for kind, stars in pairs(B.BLADE_STARS) do
    for look, colour in pairs(B.BLADE_LIGHT) do
        blades["RVFBody.Elven" .. kind .. look] = { stars = stars, colour = colour, model = "RVFBody.RVFElven" .. kind .. look }
    end
end

function B.bladeOf(item)
    return item and blades[item:getFullType()]
end

function B.bladeWarns(item)
    local grade = B.bladeOf(item) and B.GRADE_BY_ID[item:getModData().rvfGrade or ""]
    return grade ~= nil and grade.rank >= B.GRADE_BY_ID.fine.rank
end

function B.bladeModel(blade, lit)
    return lit > 0 and blade.model .. "_" .. lit or blade.model
end

function B.starsLit(blade, distance, range)
    if not distance or distance > range then return 0 end
    local closeness = math.min(1, (range - distance) / (range - B.BLADE_FULL_AT))
    return 1 + math.floor(closeness * (blade.stars - 1) + 0.0001)
end
