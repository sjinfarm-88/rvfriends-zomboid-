require "RVFHandheld/Perks"

local H = RVFHandheld
local Tree = {}
H.Tree = Tree

function Tree.rank(ranks, perk)
    return ranks[perk.id] or 0
end

function Tree.pointsOn(ranks, roadId)
    local points = 0
    for _, perk in ipairs(H.roadById[roadId].perks) do points = points + Tree.rank(ranks, perk) end
    return points
end

function Tree.pointsSpent(ranks)
    local points = 0
    for _, count in pairs(ranks) do points = points + count end
    return points
end

function Tree.keystonesHeld(ranks)
    local held = 0
    for _, perk in ipairs(H.PERKS) do
        if perk.keystone and Tree.rank(ranks, perk) > 0 then held = held + 1 end
    end
    return held
end

function Tree.works(perk)
    return perk.stage == 1 and not (perk.single and isMultiplayer()) and (not perk.needsMod or H.modIsOn(perk.needsMod))
end

local function milesOpen(ranks, perk)
    if perk.pair then
        for _, roadId in ipairs(perk.pair) do
            if Tree.pointsOn(ranks, roadId) < H.JUNCTION_POINTS then return false end
        end
        return true
    end
    return Tree.pointsOn(ranks, perk.road) - Tree.rank(ranks, perk) >= perk.mile
end

-- Returns nil when a rank can be bought, or the reason: "later", "single", "mod", "full", "junction", "miles" (+ points missing), "keystones"
function Tree.lock(ranks, perk)
    if perk.stage ~= 1 then return "later" end
    if not Tree.works(perk) then return perk.needsMod and "mod" or "single" end
    if Tree.rank(ranks, perk) >= perk.max then return "full" end
    if not milesOpen(ranks, perk) then
        if perk.pair then return "junction" end
        return "miles", perk.mile - (Tree.pointsOn(ranks, perk.road) - Tree.rank(ranks, perk))
    end
    if perk.keystone and Tree.keystonesHeld(ranks) >= H.MAX_KEYSTONES then return "keystones" end
    return nil
end

function Tree.isValid(ranks)
    if Tree.keystonesHeld(ranks) > H.MAX_KEYSTONES then return false end
    for id, count in pairs(ranks) do
        local perk = H.perkById[id]
        if not perk or count > perk.max or not milesOpen(ranks, perk) then return false end
    end
    return true
end

function Tree.copy(ranks)
    local out = {}
    for id, count in pairs(ranks) do out[id] = count end
    return out
end

local function buyInto(ranks, steps, perk)
    ranks[perk.id] = Tree.rank(ranks, perk) + 1
    steps[#steps + 1] = perk.id
end

local function fillRoad(ranks, steps, roadId, wanted, skip)
    local progress = true
    while progress and Tree.pointsOn(ranks, roadId) - (skip and Tree.rank(ranks, skip) or 0) < wanted do
        progress = false
        for _, perk in ipairs(H.roadById[roadId].perks) do
            if perk ~= skip and not perk.keystone and Tree.lock(ranks, perk) == nil then
                buyInto(ranks, steps, perk)
                progress = true
                break
            end
        end
    end
    return Tree.pointsOn(ranks, roadId) - (skip and Tree.rank(ranks, skip) or 0) >= wanted
end

-- The shortest list of perk ids that ends with one more rank of this perk, or nil when today's perks can't reach it
function Tree.routeTo(ranks, perk)
    local plan, steps = Tree.copy(ranks), {}
    if perk.stage ~= 1 or not Tree.works(perk) or Tree.rank(plan, perk) >= perk.max then return nil end
    if perk.pair then
        for _, roadId in ipairs(perk.pair) do
            if not fillRoad(plan, steps, roadId, H.JUNCTION_POINTS) then return nil end
        end
    elseif not fillRoad(plan, steps, perk.road, perk.mile, perk) then
        return nil
    end
    if Tree.lock(plan, perk) ~= nil then return nil end
    buyInto(plan, steps, perk)
    return steps
end

function Tree.buyAll(ranks, ids, points)
    local after = Tree.copy(ranks)
    if type(ids) ~= "table" or #ids == 0 or #ids > points then return nil end
    for _, id in ipairs(ids) do
        local perk = H.perkById[id]
        if not perk or Tree.lock(after, perk) ~= nil then return nil end
        after[id] = Tree.rank(after, perk) + 1
    end
    return after
end
