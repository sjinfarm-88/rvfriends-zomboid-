RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.OWN_HAIR = "RVFHair_"
M.OWN_CUTS = { F = { long = "RVFHair_Loose", short = "RVFHair_Short" }, M = {} }

function M.isOwnHair(name)
    return type(name) == "string" and name:sub(1, #M.OWN_HAIR) == M.OWN_HAIR
end

local function styles(female)
    local all = getHairStylesInstance()
    return female and all:getAllFemaleStyles() or all:getAllMaleStyles()
end

-- Our hair is made for the size of our own heads.
function M.fitsOwnHair(body)
    return body ~= nil and M.BODIES_FOR_HEADS[body] == true
end

-- Every style of ours somebody can choose, without the versions for under a hat.
function M.ownHair(female)
    local out = {}
    local all = styles(female)
    for i = 0, all:size() - 1 do
        local style = all:get(i)
        if M.isOwnHair(style:getName()) and style:getLevel() > 0 then out[#out + 1] = style:getName() end
    end
    return out
end

local function offer(style, cut)
    local choices = style:getTrimChoices()
    if cut and style:getName() ~= cut and not choices:contains(cut) then choices:add(cut) end
end

function M.offerOwnCuts(female)
    local cuts = M.OWN_CUTS[female and "F" or "M"]
    local all = styles(female)
    for i = 0, all:size() - 1 do
        local style = all:get(i)
        if not style:isAttachedHair() then
            if style:getLevel() >= 3 then offer(style, cuts.long) end
            if style:getLevel() >= 1 then offer(style, cuts.short) end
        end
    end
end
