require "RVFBody/Content"

local B = RVFBody

B.CALM_TILES = 10
local CALM = { woodelf = { born = 0.20, level = 0.04 }, halfelf = { born = 0.10, level = 0.04 } }
local PATH = { beastfriend = 0.4 }

--- 0 is no calm at all, 1 the most an elf can grow into; the sandbox setting can go past it
function B.animalCalm(rec)
    local c = CALM[rec.heritage]
    if not c then return 0 end
    local calm = c.born + c.level * (rec.genes and rec.genes.level or 1) + (PATH[rec.branch] or 0)
    return math.min(1, calm) * B.sandbox("AnimalCalm", 1)
end

--- How much further off a calm walker seems to a wild animal, by the same rule as AnimalCalm.java
function B.wildCloser(calm)
    return 1 + 2 * calm
end

function B.farmMinute(calm, stress, trust)
    local most = math.min(100, 40 + 50 * calm)
    if trust < most then trust = math.min(most, trust + 0.3 * calm * (100 - stress) / 100) end
    return -1.5 * calm, trust
end
