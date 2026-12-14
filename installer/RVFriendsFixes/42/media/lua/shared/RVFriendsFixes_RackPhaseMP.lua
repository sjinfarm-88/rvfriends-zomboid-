-- The game sends a timed action's fields by the PARAMETER NAMES of its new() (NetTimedAction.set). Fletcher
-- wraps new with "...", which has no name. Mods load in list order: Gunworks and Fletcher stand above ours
require "TimedActions/ISRackFirearm"

local current = ISRackFirearm.new
if type(current) == "function" and not ISRackFirearm.rvf_rackPhaseNamed then
    ISRackFirearm.rvf_rackPhaseNamed = true
    ISRackFirearm.new = function(self, character, gun, gunworksRackPhase)
        return current(self, character, gun, gunworksRackPhase)
    end
    print("[RVFriendsFixes] multiplayer rack strokes: ISRackFirearm:new sends gunworksRackPhase again")
end
