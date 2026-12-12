-- RVFriends local patch (added 2026-12-06 at Trevor's request, not part of the mod).
-- Switches off the shared panel/doorway discovery sweep (NRE_Scan), which feeds only the
-- call-panel status lights and floor signs. Under Project Viewpoint's 3D camera the status
-- lights are drawn at the wrong screen spot (two white dots sliding along the screen edge),
-- and the sweep cost ~7 ms per tick indoors. Elevators, calling and riding are unaffected.
-- Undo: delete this file.
NicksRideableElevators = NicksRideableElevators or {}
NicksRideableElevators.Scan = NicksRideableElevators.Scan or { panels = {}, signs = {} }
NicksRideableElevators.Scan.suspended = true
NicksRideableElevators.Scan.panels = {}
NicksRideableElevators.Scan.signs = {}
print("[NicksRideableElevators/RVFriends] panel scan suspended (local patch)")
