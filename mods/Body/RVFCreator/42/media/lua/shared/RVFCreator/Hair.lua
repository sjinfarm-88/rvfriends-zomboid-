RVFCreator = RVFCreator or {}
local H = {}
RVFCreator.Hair = H

local function find(female, id)
    local all = getHairStylesInstance()
    return female and all:FindFemaleStyle(id) or all:FindMaleStyle(id)
end

function H.isOurs(id)
    return RVFBodyModel ~= nil and RVFBodyModel.isOwnHair ~= nil and RVFBodyModel.isOwnHair(id) == true
end

function H.valid(female, id)
    local style = find(female, id)
    return style ~= nil and (H.isOurs(id) or not style:isNoChoose())
end

local function ours(female, body)
    local model = RVFBodyModel
    if not model or not model.ownHair or not model.fitsOwnHair or not model.fitsOwnHair(body) then return {} end
    return model.ownHair(female)
end

-- Every style to offer on this body: bald, then the ones made for our heads, then the game's
function H.list(female, body)
    local out, rest = {}, {}
    local all = getAllHairStyles(female)
    for i = 0, all:size() - 1 do
        local id = all:get(i)
        local style = find(female, id)
        if not H.isOurs(id) and not (style and style:isNoChoose()) then
            table.insert(id == "" and out or rest, id)
        end
    end
    for _, id in ipairs(ours(female, body)) do table.insert(out, id) end
    for _, id in ipairs(rest) do table.insert(out, id) end
    return out
end
