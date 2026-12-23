RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.OWN_HEAD = "none"
M.HEAD_ITEM = "RVFBodyModel.Head_"
M.BODIES_FOR_HEADS = { F_ElfSlender = true }

-- "default" lists the peoples who get this head when nothing was picked.
M.HEADS = {
    { id = "F_HighElf", sex = "F", default = { highelf = true } },
}

local function sexOf(female)
    return female and "F" or "M"
end

function M.headFor(look, heritage, female)
    local body = M.bodyNameFor(look, heritage, female)
    if not body or not M.BODIES_FOR_HEADS[body] then return nil end
    local picked = look and look.head
    if picked == M.OWN_HEAD then return nil end
    local usual
    for _, head in ipairs(M.HEADS) do
        if head.sex == sexOf(female) then
            if head.id == picked then return head.id end
            if head.default and head.default[heritage] then usual = usual or head.id end
        end
    end
    return usual
end

function M.headItemFor(look, heritage, female)
    local id = M.headFor(look, heritage, female)
    return id and M.HEAD_ITEM .. id or nil
end

-- For the creator: every head this player can pick. body is optional, for a build that is not saved yet.
function M.heads(sex, heritage, body)
    local out = {}
    local name = body or sex .. "_" .. (M.isElven(heritage) and "ElfSlender" or "Average")
    if not M.BODIES_FOR_HEADS[name] then return out end
    for _, head in ipairs(M.HEADS) do
        if head.sex == sex then
            out[#out + 1] = { id = head.id, name = getText("UI_RVFBodyModel_Head_" .. head.id),
                default = head.default ~= nil and head.default[heritage] == true }
        end
    end
    return out
end
