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
