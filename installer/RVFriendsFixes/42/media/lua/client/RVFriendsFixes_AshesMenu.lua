-- RVFriends Fixes, part 2: the base game's right-click menu error (42.22.2).
--
-- ISWorldObjectContextMenuLogic.fetch (Java) runs once for every object on the clicked square. When
-- the player carries a tool that can clear ashes, it reads the object's sprite name to look for
-- burnt-floor tiles and calls .equals on it without checking for null. An object whose sprite has no
-- name (and that has no sprite name of its own) then throws a NullPointerException, and the whole
-- right-click menu for that square is lost.
--
-- This file puts a small Lua function in front of that Java function. For an object that would hit
-- the null name, the sprite gets an empty name for the length of the one call (an empty name
-- matches no tile, so the game simply finds "not ashes"), and the name is cleared again straight
-- after. Everything else goes to the game's function untouched.
local TAG = "[RVFriendsFixes] "
local original = nil
local reports = 0
local MAX_REPORTS = 5

-- The object's sprite, if the game's ashes check would trip over it; nil otherwise.
local function namelessSprite(v)
    local sprite = v:getSprite()
    if sprite ~= nil and sprite:getName() == nil and v:getSpriteName() == nil then
        return sprite
    end
    return nil
end

local function report(v)
    if reports >= MAX_REPORTS then return end
    reports = reports + 1
    local ok, text = pcall(function()
        local sq = v:getSquare()
        local where = sq and (sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ()) or "?"
        return tostring(v:getObjectName()) .. " '" .. tostring(v:getName()) .. "' at " .. where
    end)
    print(TAG .. "right-click menu: kept the game's ashes check from failing on an object with a nameless sprite: "
        .. (ok and text or tostring(v)))
end

local function guarded(fetch, v, player, doSquare, ...)
    local sprite = nil
    if doSquare and v ~= nil then
        local ok, found = pcall(namelessSprite, v)
        if ok then sprite = found end
    end
    if sprite == nil then
        return original(fetch, v, player, doSquare, ...)
    end
    local tilename = fetch.tilename
    sprite:setName("")
    local ok, err = pcall(original, fetch, v, player, doSquare, ...)
    sprite:setName(nil)
    fetch.tilename = tilename      -- the empty name must not reach the menu's tile name
    report(v)
    if not ok then error(err, 0) end
end

local function install()
    local logic = ISWorldObjectContextMenuLogic
    if type(logic) ~= "table" or logic.fetch == nil then
        print(TAG .. "right-click menu fix NOT active: the game's ISWorldObjectContextMenuLogic.fetch was not found")
        return
    end
    if logic.fetch == guarded then return end
    original = logic.fetch
    logic.fetch = guarded
    if logic.fetch == guarded then
        print(TAG .. "right-click menu fix active (ashes check guarded)")
    else
        print(TAG .. "right-click menu fix NOT active: the game's function could not be replaced")
    end
end

install()
Events.OnGameStart.Add(function()
    -- a later file may have put its own function in place; ours stays inside it, nothing to redo
    if original == nil then install() end
end)
