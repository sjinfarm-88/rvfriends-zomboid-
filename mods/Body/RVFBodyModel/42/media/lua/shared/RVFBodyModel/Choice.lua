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
