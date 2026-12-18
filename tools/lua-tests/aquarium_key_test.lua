local G = dofile("tools/lua-tests/game.lua")
local FILE = "installer/RVFriendsFixes/42/media/lua/client/RVFriendsFixes_AquariumKey.lua"

Keyboard = { KEY_BACKSLASH = 43 }
local F7 = 65
local chosen = Keyboard.KEY_BACKSLASH
local opened = 0
KnoxAquarium = { debugKey = function() return chosen end }
local aquarium = KnoxAquarium
local function press(key)
    if key ~= aquarium.debugKey() then return end
    opened = opened + 1
end

dofile(FILE)
press(Keyboard.KEY_BACKSLASH)
G.same(opened, 1, "before the game starts nothing is changed")

opened = 0
G.fire("OnGameStart")
G.same(G.logged("no longer open on backslash"), 1, "at game start the fix says so once")
press(Keyboard.KEY_BACKSLASH)
G.same(opened, 0, "backslash no longer opens the beta tools")

chosen = F7
press(F7)
G.same(opened, 1, "another key chosen in Knox Aquarium's options still opens them")
press(Keyboard.KEY_BACKSLASH)
G.same(opened, 1, "and backslash still does not")

G.fire("OnGameStart")
G.same(G.logged("no longer open on backslash"), 1, "a second game start does not wrap twice")

KnoxAquarium = nil
G.fire("OnGameStart")
G.same(G.logged("no longer open on backslash"), 1, "without Knox Aquarium on the list nothing happens")

G.finish()
