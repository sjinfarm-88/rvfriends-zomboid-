local G = dofile("tools/lua-tests/game.lua")
local FILE = "installer/RVFriendsFixes/42/media/lua/client/RVFriendsFixes_NeatSkills.lua"

local active = { NeatUI_CharacterInfo = true }
function getActivatedMods() return { contains = function(_, id) return active[id] == true end } end
xpSystemText = { skills = "Skills", health = "Health" }

local window = { visible = false, view = nil }
function window:toggleView(name)
    if self.visible and self.view == name then self.visible = false
    else self.visible, self.view = true, name end
end
function getPlayerInfoPanel(num) return num == 0 and window or nil end

local hubOpen, opened, switched, freed = false, {}, {}, 0
local VPScreen = {}
function VPScreen.switchTo(_, id) switched[#switched + 1] = id; return true end
ViewpointUI = {
    Legacy = { neatWindowsPatched = true, openWindow = function(opener) freed = freed + 1; opener() end },
    Hub = {
        open = function(id) opened[#opened + 1] = id; hubOpen = true end,
        isOpen = function() return hubOpen end,
        close = function() hubOpen = false end,
    },
    UI = { VPScreen = VPScreen },
    Util = { player = function() return G.player({ num = 0 }) end },
}

dofile(FILE)
ViewpointUI.Hub.open("skills")
G.same(window.visible, false, "before the game starts nothing is patched")
G.same(opened[1], "skills", "and the skills tab opens as before")

opened = {}
active.NeatUI_CharacterInfo = false
G.fire("OnGameStart")
G.same(G.logged("Skills key"), 0, "without NeatUI Character Info on the list nothing is patched")
active.NeatUI_CharacterInfo = true
G.fire("OnGameStart")
G.same(G.logged("Skills key opens the NeatUI character window"), 1, "at game start the patch says so once")

ViewpointUI.Hub.open("skills")
G.same(window.visible and window.view, "Skills", "the Skills key opens the game's window on Skills")
G.same(#opened, 0, "without opening Interface's tab")
G.same(freed, 1, "with the cursor freed through Interface")
ViewpointUI.Hub.open("skills")
G.same(window.visible, false, "a second press closes it, as the game's own key does")

ViewpointUI.Hub.open("inventory")
G.same(opened[1], "inventory", "other tabs open in Interface as before")

window.visible = false
G.same(VPScreen.switchTo({}, "skills"), true, "the side rail's Skills icon is handled")
G.same(window.visible and window.view, "Skills", "and opens the same window")
G.same(hubOpen, false, "closing Interface's screen first")
VPScreen.switchTo({}, "health")
G.same(switched[1], "health", "the rail's other icons switch as before")

G.fire("OnGameStart")
G.same(G.logged("Skills key opens the NeatUI character window"), 1, "a third game start does not patch twice")

G.finish()
