-- The game looks for a map tile's entity only among its own (module Base), so a mod's entity on a map tile errors once per tile.
-- Taking the mark off those tiles changes nothing else: what players build gets its entity from the build menu.
local function clearTile(tileName, entityName)
    local sprite = getSprite(tileName)
    local props = sprite and sprite:getProperties()
    if not props or not props:has(IsoFlagType.EntityScript) or props:get("EntityScriptName") ~= entityName then return 0 end
    props:unset(IsoFlagType.EntityScript)
    props:unset("EntityScriptName")
    return 1
end

local function clearLostEntities()
    local manager = getScriptManager()
    local entities = manager:getAllGameEntities()
    local cleared = 0
    for i = 0, entities:size() - 1 do
        local entity = entities:get(i)
        local name = entity:getName()
        local config = entity:getModuleName() ~= "Base" and entity:getComponentScriptFor(ComponentType.SpriteConfig)
        if config and not manager:getGameEntityScript(name) then
            local tiles = config:getAllTileNames()
            for t = 0, tiles:size() - 1 do cleared = cleared + clearTile(tiles:get(t), name) end
        end
    end
    print("[RVFLogFixes] map tiles freed from entities the game can't find: " .. cleared)
end

Events.OnLoadedTileDefinitions.Add(clearLostEntities)
