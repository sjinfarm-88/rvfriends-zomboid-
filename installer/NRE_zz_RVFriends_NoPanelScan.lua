-- Local patch, not part of Nick's Rideable Elevators: the setup copies it into that mod's folder.
-- Scan.suspended is the mod's own switch, read at the top of each sweep step; riding is not affected
NicksRideableElevators = NicksRideableElevators or {}
NicksRideableElevators.Scan = NicksRideableElevators.Scan or { panels = {}, signs = {} }
NicksRideableElevators.Scan.suspended = true
NicksRideableElevators.Scan.panels = {}
NicksRideableElevators.Scan.signs = {}
print("[NicksRideableElevators/RVFriends] panel scan suspended (local patch)")
