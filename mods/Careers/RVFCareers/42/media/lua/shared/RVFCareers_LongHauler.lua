require "RVFCareers_Spawn"
local R = RVFCareers
local OURS, JOB_FAIRS = "rvfriendscareers:rvf_longhauler2", "hydecojobfair:longhauler"
R.LESS_TIRED = 1 / 3

local function trait(id) return CharacterTrait.get(ResourceLocation.of(id)) end

-- The game adds tiredness on the server, or in single player: a third of what a minute in a vehicle added goes again
local tiredness = {}
function R.easeDrivers()
    if not R.authority() then return end
    local longHauler = trait(OURS)
    for _, player in ipairs(R.players()) do
        local key, stats = R.playerKey(player), player:getStats()
        local now = stats:get(CharacterStat.FATIGUE)
        local added = now - (tiredness[key] or now)
        if added > 0 and player:getVehicle() and player:hasTrait(longHauler) then
            stats:remove(CharacterStat.FATIGUE, added * R.LESS_TIRED)
            now = stats:get(CharacterStat.FATIGUE)
        end
        tiredness[key] = now
    end
end

-- HydeCo Job Fair sells a Long Hauler of its own. Named in our script, it would break the creation screen without Job Fair
function R.keepApart()
    local ours, theirs = trait(OURS), trait(JOB_FAIRS)
    if not theirs then return end
    if CharacterTraitDefinition.getCharacterTraitDefinition(ours) and CharacterTraitDefinition.getCharacterTraitDefinition(theirs) then
        CharacterTraitDefinition.setMutualExclusive(ours, theirs)
        R.log("Job Fair's Long Hauler cannot be bought on top of ours")
    end
end

if Events then
    if Events.EveryOneMinute then Events.EveryOneMinute.Add(R.easeDrivers) end
    if Events.OnGameBoot then Events.OnGameBoot.Add(R.keepApart) end
end

return R
