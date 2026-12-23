RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.GAME_BODY = "game"

function M.everyoneAverage()
    local opts = SandboxVars and SandboxVars.RVFBodyModel
    return opts ~= nil and opts.EveryoneAverage == true
end

function M.wearsOurBody(look)
    local picked = look and look.body
    if picked then return picked ~= M.GAME_BODY end
    return M.everyoneAverage()
end

function M.isElven(heritage)
    local h = RVFBody and RVFBody.heritages and RVFBody.heritages[heritage]
    return h ~= nil and h.elven == true and heritage ~= "halfelf"
end

function M.bodyNameFor(look, heritage, female)
    if not M.wearsOurBody(look) then return nil end
    local picked = look and look.body
    if picked and (type(RVFBodyModel_isKnown) ~= "function" or RVFBodyModel_isKnown(picked)) then return picked end
    return (female and "F_" or "M_") .. (M.isElven(heritage) and "ElfSlender" or "Average")
end

M.HEIGHTS = {
    human = { min = 95, max = 105, default = 100 },
    halfelf = { min = 97, max = 107, default = 102 },
    highelf = { min = 103, max = 110, default = 106 },
    woodelf = { min = 94, max = 101, default = 97 },
    darkelf = { min = 98, max = 105, default = 101 },
}

function M.heightRange(heritage)
    if RVFBody and type(RVFBody.heightRange) == "function" then
        local range = RVFBody.heightRange(heritage)
        if type(range) == "table" and range.min and range.max and range.default then return range end
    end
    return M.HEIGHTS[heritage] or M.HEIGHTS.human
end

-- rec is the player's record from RVF Body; the answer is in percent.
function M.heightIn(rec)
    local range = M.heightRange(rec and rec.heritage)
    local picked = tonumber(rec and rec.look and rec.look.height)
    if not picked then return range.default end
    return math.max(range.min, math.min(range.max, picked))
end

M.BODY_ITEM = "RVFBodyModel.Body"

function M.markFor(rec, female)
    local body = M.bodyNameFor(rec and rec.look, rec and rec.heritage, female)
    if not body then return nil end
    local tone = M.elvenTone(rec and rec.look, rec and rec.heritage)
    return string.format("%s/%d", body, math.floor(M.heightIn(rec) + 0.5)) .. (tone and "/" .. tone or "")
end

-- An unseen piece names body, height and elven tone, which the game doesn't save with a dead player; nil takes it off. True when something changed.
function M.markBody(human, mark)
    local visuals = human:getBodyVisuals()
    for i = 0, visuals:size() - 1 do
        local visual = visuals:get(i)
        if visual:getItemType() == M.BODY_ITEM then
            if visual:getAlternateModelName() == mark then return false end
            if mark then visual:setAlternateModelName(mark) else human:removeBodyVisualFromItemType(M.BODY_ITEM) end
            return true
        end
    end
    local visual = mark and human:addBodyVisualFromItemType(M.BODY_ITEM)
    if not visual then return false end
    visual:setAlternateModelName(mark)
    return true
end

-- The elven tone a dressed character is drawn in, or nil.
function M.wornTone(human)
    local visuals = human:getBodyVisuals()
    for i = 0, visuals:size() - 1 do
        local visual = visuals:get(i)
        if visual:getItemType() == M.BODY_ITEM then return (visual:getAlternateModelName() or ""):match("^[^/]+/%d+/(%w+)$") end
    end
    return nil
end
