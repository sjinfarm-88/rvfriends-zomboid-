require "RVFUI/Core"

local UI = RVFUI
UI.Inventory = UI.Inventory or {}
if UI.Inventory.Moves then return end

local Moves = {}
UI.Inventory.Moves = Moves

local function interface()
    local inv = ViewpointUI and ViewpointUI.Inventory
    return inv and inv.Actions
end

local function guarded(what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then UI.log(what .. " failed: " .. tostring(err)) end
end

local function isFloor(container)
    return container ~= nil and container:getType() == "floor"
end

local function vanillaMove(player, items, dest)
    local pn = player:getPlayerNum()
    if isFloor(dest) then
        ISInventoryPaneContextMenu.onDropItems(items, pn)
        return
    end
    local groups, order = {}, {}
    for _, item in ipairs(items) do
        local src = item:getContainer()
        local walk = dest
        if src and not src:isInCharacterInventory(player) and not isFloor(src) then walk = src end
        if not groups[walk] then
            groups[walk] = {}
            table.insert(order, walk)
        end
        table.insert(groups[walk], item)
    end
    local function queue(list)
        for _, item in ipairs(list) do
            if item:getContainer() ~= dest and dest:isItemAllowed(item) then
                if player:isEquipped(item) then ISTimedActionQueue.add(ISUnequipAction:new(player, item, 50)) end
                ISTimedActionQueue.add(ISInventoryTransferUtil.newInventoryTransferAction(player, item, item:getContainer(), dest))
            end
        end
    end
    if #order == 0 or not luautils.walkToContainer(order[1], pn) then return end
    queue(groups[order[1]])
    for k = 2, #order do
        local walk = order[k]
        ISTimedActionQueue.queueActions(player, function()
            if luautils.walkToContainer(walk, pn) then queue(groups[walk]) end
        end)
    end
end

function Moves.move(player, items, dest)
    if not player or not dest or #items == 0 then return end
    local actions = interface()
    if actions and actions.move then
        guarded("move", actions.move, player, items, dest)
    else
        guarded("move", vanillaMove, player, items, dest)
    end
end

function Moves.takeAll(player, container)
    local actions = interface()
    if actions and actions.takeAll then
        guarded("take all", actions.takeAll, player, container)
        return
    end
    local list = {}
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if not item:isHidden() and not item:isUnwanted(player) then table.insert(list, item) end
    end
    Moves.move(player, list, player:getInventory())
end

function Moves.looseItems(player)
    local hotbar = getPlayerHotbar(player:getPlayerNum())
    local list = {}
    local items = player:getInventory():getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if not item:isEquipped() and not item:isFavorite() and not item:isHidden()
                and not instanceof(item, "KeyRing") and not (hotbar and hotbar:isInHotbar(item)) then
            table.insert(list, item)
        end
    end
    return list
end

function Moves.storeAll(player, dest)
    local actions = interface()
    if actions and actions.storeAll then
        guarded("put loose in", actions.storeAll, player, dest)
        return
    end
    Moves.move(player, Moves.looseItems(player), dest)
end

function Moves.stackInto(player, entries)
    local homes = {}
    for _, e in ipairs(entries) do
        if not e.locked and not e.floor then
            local items = e.container:getItems()
            for i = 0, items:size() - 1 do
                local t = items:get(i):getFullType()
                homes[t] = homes[t] or e.container
            end
        end
    end
    local byHome, order = {}, {}
    for _, item in ipairs(Moves.looseItems(player)) do
        local home = homes[item:getFullType()]
        if home then
            if not byHome[home] then
                byHome[home] = {}
                table.insert(order, home)
            end
            table.insert(byHome[home], item)
        end
    end
    for _, home in ipairs(order) do Moves.move(player, byHome[home], home) end
    return #order
end

function Moves.use(player, item)
    local actions = interface()
    local pn = player:getPlayerNum()
    if instanceof(item, "Clothing") or (instanceof(item, "InventoryContainer") and item:canBeEquipped() ~= nil) then
        if actions and actions.wear then guarded("wear", actions.wear, player, item)
        else guarded("wear", ISInventoryPaneContextMenu.wearItem, item, pn) end
        return
    end
    if actions and actions.equip then
        guarded("equip", actions.equip, player, item, true)
    else
        guarded("equip", ISInventoryPaneContextMenu.equipWeapon, item, true, item:isTwoHandWeapon(), pn)
    end
end

function Moves.toggleStar(items)
    if #items == 0 then return end
    local star = not items[1]:isFavorite()
    for _, item in ipairs(items) do item:setFavorite(star, true) end
end

function Moves.menu(panel, items, inPlayer, x, y, extra)
    local player = panel.rvf and panel.rvf.player or UI.player()
    local pn = player:getPlayerNum()
    local actions = interface()
    if panel.rvf and panel.rvf.host == "hub" and panel.rvf.openMenu and actions and actions.itemMenu then
        local list = {}
        for _, e in ipairs(extra or {}) do table.insert(list, e) end
        local ok, entries = pcall(actions.itemMenu, player, items, inPlayer)
        if ok and entries then
            if actions.groupMenu then
                local okG, grouped = pcall(actions.groupMenu, entries, items[1])
                if okG and grouped then entries = grouped end
            end
            for _, e in ipairs(entries) do table.insert(list, e) end
        end
        panel.rvf.openMenu(x, y, items[1]:getDisplayName(), list)
        return
    end
    local menu = ISInventoryPaneContextMenu.createMenu(pn, inPlayer, items, panel:getAbsoluteX() + x, panel:getAbsoluteY() + y)
    if menu and extra and #extra > 0 and menu.addOptionOnTop then
        for i = #extra, 1, -1 do
            local e = extra[i]
            menu:addOptionOnTop(e.label, nil, e.run)
        end
    end
end
