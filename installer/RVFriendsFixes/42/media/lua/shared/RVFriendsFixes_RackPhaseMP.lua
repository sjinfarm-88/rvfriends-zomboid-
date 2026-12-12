-- RVFriendsFixes: multiplayer rack strokes (Guns of Marz pumps, levers, revolvers, bolt actions).
--
-- In multiplayer the game sends a timed action to the server by reading the PARAMETER NAMES of the
-- action class's "new" function and sending the action's fields with those names (42.22
-- NetTimedAction.set). Gunworks declares ISRackFirearm:new(character, gun, gunworksRackPhase), so the
-- stroke ("open" / "close") reaches the server. Fletcher: Archery Overhaul (Workshop 3813857786, 0.13.0)
-- wraps it as function(self, character, gun, ...) to keep bow racks going while running; a "..." has no
-- name, so the stroke is no longer sent. The server then runs every stroke as a full rack: the opening
-- stroke after a shot chambers a shell and the closing one chambers another, and the closing stroke after
-- a shell loaded by hand into the chamber throws that shell out.
--
-- This puts the name back: the same call, with the third argument named. Fletcher's wrapper (and so its
-- bow behaviour) and Gunworks' constructor still run, unchanged. Loaded after both (end of the mod list).
require "TimedActions/ISRackFirearm"

local current = ISRackFirearm.new
if type(current) == "function" and not ISRackFirearm.rvf_rackPhaseNamed then
    ISRackFirearm.rvf_rackPhaseNamed = true
    ISRackFirearm.new = function(self, character, gun, gunworksRackPhase)
        return current(self, character, gun, gunworksRackPhase)
    end
    print("[RVFriendsFixes] multiplayer rack strokes: ISRackFirearm:new sends gunworksRackPhase again")
end
