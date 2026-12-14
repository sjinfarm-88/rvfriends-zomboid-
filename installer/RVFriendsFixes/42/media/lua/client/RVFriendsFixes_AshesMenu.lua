-- 42.22.2: fetch (Java) calls .equals on a null sprite name when an ash-clearing tool is carried: the menu is lost
local TAG = "[RVFriendsFixes] "
local original = nil
local reports = 0
local MAX_REPORTS = 5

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
    -- An empty name matches no tile; nil and the menu's own tile name go back straight after the call
    sprite:setName("")
    local ok, err = pcall(original, fetch, v, player, doSquare, ...)
    sprite:setName(nil)
    fetch.tilename = tilename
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
    if original == nil then install() end
end)
