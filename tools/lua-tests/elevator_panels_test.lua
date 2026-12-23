local G = dofile("tools/lua-tests/game.lua")
local FILE = "mods/Fixes/RVFFixes/42/media/lua/client/RVFFixes_ElevatorPanels.lua"

local active = {}
function getActivatedMods() return { contains = function(_, id) return active[id] == true end } end

NicksRideableElevators = nil
dofile(FILE)
G.check(rawget(_G, "NicksRideableElevators") == nil, "without the elevators mod nothing is made")

local scan = { suspended = false, panels = { 1 }, signs = { 2 } }
NicksRideableElevators = { Scan = scan }
active.NicksRideableElevators = true
dofile(FILE)
G.check(NicksRideableElevators.Scan == scan, "the mod's own scan table is kept")
G.check(scan.suspended == true and #scan.panels == 0 and #scan.signs == 0, "its scan is switched off and its lists emptied")

NicksRideableElevators = nil
dofile(FILE)
G.check(NicksRideableElevators.Scan.suspended == true, "loaded before the mod's scan file, the switch is waiting for it")

G.finish()
