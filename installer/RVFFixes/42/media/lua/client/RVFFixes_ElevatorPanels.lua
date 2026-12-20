-- Nick's Rideable Elevators: its panel scan only lights call panels and floor signs, which Viewpoint draws as two
-- white dots at the screen edge, and costs about 7 ms per tick indoors. Scan.suspended is its own switch; riding is unaffected.
if not getActivatedMods():contains("NicksRideableElevators") then return end

local elevators = rawget(_G, "NicksRideableElevators") or {}
NicksRideableElevators = elevators
elevators.Scan = elevators.Scan or { panels = {}, signs = {} }
elevators.Scan.suspended = true
elevators.Scan.panels = {}
elevators.Scan.signs = {}
print("[RVFFixes] Nick's Rideable Elevators panel scan off")
