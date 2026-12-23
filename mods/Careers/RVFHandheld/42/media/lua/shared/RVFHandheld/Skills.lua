require "RVFHandheld/Core"

local H = RVFHandheld

local BODY = { Strength = true, Fitness = true }
local FIGHTING = { Axe = true, Blunt = true, SmallBlunt = true, LongBlade = true, SmallBlade = true, Spear = true, Aiming = true,
    Reloading = true, Sprinting = true, Lightfoot = true, Sneak = true, Nimble = true, Maintenance = true }
local BUILDING = { Woodwork = true, MetalWelding = true, Masonry = true, Electricity = true }

function H.isBodySkill(id) return BODY[id] == true end
function H.isWorkSkill(id) return not BODY[id] and not FIGHTING[id] end
function H.isBuildingSkill(id) return BUILDING[id] == true end

function H.skills()
    if H.skillList then return H.skillList end
    local list = {}
    for i = 0, Perks.getMaxIndex() - 1 do
        local perk = PerkFactory.getPerk(Perks.fromIndex(i))
        local parent = perk and perk:getParent()
        if parent and parent ~= Perks.None then
            list[#list + 1] = { id = perk:getId(), name = perk:getName(), type = perk:getType() }
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    if #list > 0 then H.skillList = list end
    return list
end

function H.skill(id)
    for _, skill in ipairs(H.skills()) do
        if skill.id == id then return skill end
    end
    return nil
end

local function byLevel(player)
    local list = {}
    for _, skill in ipairs(H.skills()) do
        if not BODY[skill.id] then
            list[#list + 1] = { id = skill.id, type = skill.type, level = player:getPerkLevel(skill.type) }
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.id < b.id
    end)
    return list
end

function H.weakestSkills(player, count)
    local weakest, list = {}, byLevel(player)
    for i = 1, math.min(count, #list) do weakest[list[i].id] = true end
    return weakest
end

function H.bestSkill(player)
    local list = byLevel(player)
    return list[#list] and list[#list].id or nil
end
