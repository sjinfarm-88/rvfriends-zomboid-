require "RVFRadial/Core"
require "RVFRadial/Learn"

local R = RVFRadial
local Gather = {}
R.Gather = Gather

local HALO = { "addText", "addGoodText", "addBadText", "addTextWithArrow" }
local DEBUG_ICON = "media/textures/Item_Plumpabug_Left.png"

local function quietly(build)
    local debugMenu = DebugContextMenu and DebugContextMenu.doDebugMenu
    if debugMenu then DebugContextMenu.doDebugMenu = function() end end
    local halo = {}
    if HaloTextHelper then
        for _, name in ipairs(HALO) do
            halo[name] = HaloTextHelper[name]
            HaloTextHelper[name] = function() end
        end
    end
    local ok, result = pcall(build)
    if HaloTextHelper then
        for _, name in ipairs(HALO) do HaloTextHelper[name] = halo[name] end
    end
    if debugMenu then DebugContextMenu.doDebugMenu = debugMenu end
    return ok, result
end

local function snapshot(menu, depth, debugIcon)
    local out = {}
    if type(menu) ~= "table" or not menu.options or depth > 8 then return out end
    for i = 1, (menu.numOptions or 1) - 1 do
        local o = menu.options[i]
        if o and not o.isDefaultOption and o.name and o.name ~= "" and not (debugIcon and o.iconTexture == debugIcon) then
            local entry = { name = o.name, icon = o.iconTexture, tint = o.color, item = o.itemForTexture, tip = o.toolTip,
                            enabled = not o.notAvailable and not o.isDisabled }
            if o.subOption then
                entry.children = snapshot(menu:getSubMenu(o.subOption), depth + 1, debugIcon)
                if #entry.children == 0 then entry = nil end
            elseif o.onSelect then
                entry.fn = o.onSelect
                entry.args = { o.target, o.param1, o.param2, o.param3, o.param4, o.param5, o.param6, o.param7,
                               o.param8, o.param9, o.param10 }
                entry.n = 11
                entry.menu = true
            else
                entry = nil
            end
            if entry then out[#out + 1] = entry end
        end
    end
    return out
end
Gather.snapshot = snapshot

local function debugIcon()
    local ok, tex = pcall(getTexture, DEBUG_ICON)
    return ok and tex or nil
end

local function contextFree(playerNum)
    local open = getPlayerContextMenu(playerNum)
    if open and open:getIsVisible() then return false end
    return not getCell():getDrag(playerNum)
end

local function screenAt(playerNum, square)
    return isoToScreenX(playerNum, square:getX(), square:getY(), square:getZ()),
           isoToScreenY(playerNum, square:getX(), square:getY(), square:getZ())
end

local function addUnique(list, seen, o)
    if o ~= nil and not seen[o] then
        seen[o] = true
        list[#list + 1] = o
    end
end

function Gather.objectsOn(square, first)
    local list, seen = {}, {}
    addUnique(list, seen, first)
    if square then
        local objects = square:getObjects()
        for i = objects:size() - 1, 0, -1 do addUnique(list, seen, objects:get(i)) end
        addUnique(list, seen, square:getDeadBody())
    end
    return list
end

local function withVehicle(playerNum, vehicle, build)
    local fill, filled = ISVehicleMenu.FillMenuOutsideVehicle, false
    ISVehicleMenu.FillMenuOutsideVehicle = function(num, context, _, test)
        filled = true
        return fill(num, context, vehicle, test)
    end
    local ok, context = pcall(build)
    ISVehicleMenu.FillMenuOutsideVehicle = fill
    if not ok then error(context, 0) end
    if not filled and type(context) == "table" then fill(playerNum, context, vehicle) end
    return context
end

function Gather.wholeMenu(player, worldobjects, square, vehicle)
    local playerNum = player:getPlayerNum()
    if not contextFree(playerNum) then return nil, "a menu or placing cursor is already open" end
    local x, y = screenAt(playerNum, square)
    local function build() return ISWorldObjectContextMenu.createMenu(playerNum, worldobjects, x, y) end
    local ok, context = quietly(function()
        return vehicle and withVehicle(playerNum, vehicle, build) or build()
    end)
    local open = getPlayerContextMenu(playerNum)
    if open then open:hideAndChildren() end
    if not ok then return nil, tostring(context) end
    if type(context) ~= "table" then return nil, "the game built no menu" end
    return snapshot(context, 0, debugIcon())
end

-- Viewpoint names a thing after the first submenu, which another mod's option can be;
-- the submenu that holds one of the game's own actions names it right.
local function gameGroup(actions)
    for _, a in ipairs(actions) do
        if a.group and (a.first or a.rank) then return a.group end
    end
    return nil
end

local function titleFromGame(got)
    local title = gameGroup(got.actions)
    if not title or title == got.title then return got.title end
    local prefix = title .. ": "
    for _, a in ipairs(got.actions) do
        if a.group == title and a.name:sub(1, #prefix) == prefix then a.name = a.name:sub(#prefix + 1) end
    end
    return title
end

local function viewpointHarvest(call)
    local VI = ViewpointInteract
    local actions, target, build = VI.actions, VI.target, VI.build
    local context
    VI.build = function(...)
        local ok, built = build(...)
        if ok and type(built) == "table" then context = built end
        return ok, built
    end
    local ok, result = pcall(call)
    VI.build = build
    local mine, at = VI.actions, VI.target
    VI.actions, VI.target = actions, target
    if not ok then return nil, tostring(result) end
    if type(result) ~= "table" then return nil, "Viewpoint gathered nothing" end
    if result.why then return nil, tostring(result.why) end
    local whole = context and snapshot(context, 0, debugIcon()) or nil
    mine = mine ~= actions and mine or {}
    for i, a in ipairs(mine) do
        if not a.icon and result.icons then a.icon = result.icons[i] end
    end
    return { actions = mine, target = at, title = result.title, whole = whole }
end

local function onlyMenuFunctions(_, name)
    if type(ISRadialMenu[name]) == "function" then return function() end end
end

-- Mods read and change slices the way the game's radial keeps them, and keep data of their own on the menu.
local function standIn(playerNum)
    local menu = { slices = {}, sounds = {}, playerNum = playerNum }
    function menu:addSlice(text, texture, fn, ...)
        self.slices[#self.slices + 1] = { text = text, texture = texture, command = { fn, ... }, count = select("#", ...) }
    end
    function menu:setSliceText(index, text)
        if self.slices[index] then self.slices[index].text = text end
    end
    function menu:setSliceTexture(index, texture)
        if self.slices[index] then self.slices[index].texture = texture end
    end
    function menu:getSliceCommand(index) return self.slices[index] and self.slices[index].command end
    function menu:clear() self.slices = {} end
    function menu:isEmpty() return #self.slices == 0 end
    function menu:isReallyVisible() return false end
    function menu:getWidth() return 0 end
    function menu:getHeight() return 0 end
    return setmetatable(menu, { __index = onlyMenuFunctions })
end

local GAME_SLICE_ARGS = 6

local function entryOf(slice)
    local command = slice.command or {}
    local count = slice.count or GAME_SLICE_ARGS
    return { name = (tostring(slice.text):gsub("\n", " ")), icon = slice.texture, fn = command[1],
             args = { unpack(command, 2, count + 1) }, n = count, enabled = command[1] ~= nil }
end

function Gather.vehicleRadial(player, vehicle, inside)
    if not ISVehicleMenu then return {} end
    local radialOf, pick = getPlayerRadialMenu, ISVehicleMenu.getVehicleToInteractWith
    local menu = standIn(player:getPlayerNum())
    getPlayerRadialMenu = function() return menu end
    if vehicle then ISVehicleMenu.getVehicleToInteractWith = function() return vehicle end end
    local ok, err = pcall(inside and ISVehicleMenu.showRadialMenu or ISVehicleMenu.showRadialMenuOutside, player)
    getPlayerRadialMenu, ISVehicleMenu.getVehicleToInteractWith = radialOf, pick
    if not ok then R.once("vehicle:" .. tostring(err), "vehicle menu failed: " .. tostring(err)) end
    local entries = {}
    for _, slice in ipairs(menu.slices) do entries[#entries + 1] = entryOf(slice) end
    return entries
end

local function nameOf(object)
    if not object then return nil end
    if instanceof(object, "BaseVehicle") then return ISVehicleMenu.getVehicleDisplayName(object) end
    if instanceof(object, "IsoPlayer") then return object:getDisguisedDisplayName() end
    if instanceof(object, "IsoAnimal") and object.getFullName then return object:getFullName() end
    if instanceof(object, "IsoDeadBody") then return getText("IGUI_ItemCat_Corpse") end
    if instanceof(object, "IsoWorldInventoryObject") and object:getItem() then return object:getItem():getDisplayName() end
    local sprite = object.getSprite and object:getSprite()
    local props = sprite and sprite:getProperties()
    if props and props:has("CustomName") then
        local name = props:get("CustomName")
        if props:has("GroupName") then name = props:get("GroupName") .. " " .. name end
        return Translator.getMoveableDisplayName(name)
    end
    return nil
end
Gather.nameOf = nameOf

function Gather.picture(target)
    local object = target.object
    local icons = ViewpointInteractIcons
    local ok, tex
    if target.seated or (object and instanceof(object, "BaseVehicle")) then return nil end
    if object and instanceof(object, "IsoWorldInventoryObject") and object:getItem() then
        ok, tex = pcall(function() return object:getItem():getTex() end)
    elseif object and icons and icons.thing then
        ok, tex = pcall(icons.thing, object)
    elseif target.ground and target.square and icons and icons.ground then
        ok, tex = pcall(icons.ground, target.square)
    end
    return ok and tex or nil
end

function Gather.iconFor(entry)
    local icons = ViewpointInteractIcons
    if not (icons and icons.of and entry.fn) then return nil end
    local ok, tex = pcall(icons.of, entry)
    return ok and tex or nil
end

local function providerItems(target, player)
    local out = {}
    for _, def in ipairs(R.providers) do
        local function add(entry)
            if type(entry) == "table" and entry.name and (entry.run or entry.children) then
                if entry.enabled == nil then entry.enabled = true end
                out[#out + 1] = entry
            end
        end
        local ok, err = pcall(def.collect, target, player, add)
        if not ok then R.once("provider:" .. def.id, "provider " .. def.id .. " failed: " .. tostring(err)) end
    end
    return out
end

local function everything(page, whole)
    if not whole or #whole == 0 then return end
    if #page.items == 0 then
        page.items = whole
        page.raw = true
        return
    end
    page.items[#page.items + 1] = { name = getText("IGUI_RVFRadial_Everything"), children = whole, enabled = true, listing = true, icon = R.Icons.list }
end

local function joined(first, second)
    local out = {}
    for _, e in ipairs(first) do out[#out + 1] = e end
    for _, e in ipairs(second) do out[#out + 1] = e end
    return out
end

local function sameWords(a, b)
    if a == b then return true end
    if #a > #b then a, b = b, a end
    local after = b:sub(#a + 1, #a + 2)
    return b:sub(1, #a) == a and (after == " (" or after == " [")
end

local function offered(entries, name)
    for _, e in ipairs(entries) do
        if not e.children and sameWords(tostring(e.name), tostring(name)) then return true end
    end
    return false
end

local function without(page, entries, shown)
    local out = {}
    for _, e in ipairs(entries) do
        if not e.children and offered(shown, e.name) then page.dropped[e] = true else out[#out + 1] = e end
    end
    return out
end

local function vehicleItems(page, own, group, aimedAtThing)
    if aimedAtThing then return joined(own, without(page, group, own)) end
    local lead, rest = {}, {}
    for _, e in ipairs(own) do
        local list = e.first and lead or rest
        list[#list + 1] = e
    end
    group = without(page, group, lead)
    return joined(joined(lead, group), without(page, rest, group))
end

local function groupNamed(whole, name)
    for _, e in ipairs(whole or {}) do
        if e.children and e.name == name then return e.children end
    end
    return {}
end

local function vehicleStoodIn(player)
    return TRVEngine_rideVehicle and TRVEngine_rideVehicle(player) or nil
end

local function addAboardActions(page, player)
    local vehicle = not page.target.seated and vehicleStoodIn(player)
    if not vehicle or page.target.object == vehicle then return end
    local own = groupNamed(page.whole, nameOf(vehicle))
    if #own == 0 then return end
    if page.raw then
        page.items, page.raw = {}, nil
    elseif page.items[#page.items] and page.items[#page.items].listing then
        table.remove(page.items)
    end
    if page.target.object then
        page.items = joined(page.items, without(page, own, page.items))
    else
        page.items = joined(own, without(page, page.items, own))
        page.title = nameOf(vehicle)
    end
    everything(page, page.whole)
end

function Gather.groundActions(player, square)
    local out = {}
    local function add(key, icon, run)
        out[#out + 1] = { name = getText(key), enabled = true, icon = icon, run = run }
    end
    if luautils and luautils.walk and square ~= player:getCurrentSquare() then
        add("ContextMenu_Walk_to", R.Icons.walk, function(p) luautils.walk(p, square) end)
    end
    if ISSitOnGround and ISTimedActionQueue and not player:isSitOnGround() then
        add("ContextMenu_SitGround", R.Icons.sit, function(p) ISTimedActionQueue.add(ISSitOnGround:new(p)) end)
    end
    local search = ISSearchManager and ISSearchManager.getManager and ISSearchManager.getManager(player)
    if search and search.toggleSearchMode then
        local function toggle() search:toggleSearchMode() end
        if search.isSearchMode then
            add("IGUI_RVFRadial_SearchOff", R.Icons.searchOff, toggle)
        else
            add("IGUI_RVFRadial_SearchOn", R.Icons.searchOn, toggle)
        end
    end
    return out
end

local function groundPage(page, player, square, got)
    local own = got and got.actions or {}
    page.items = {}
    for _, e in ipairs(Gather.groundActions(player, square)) do page.items[#page.items + 1] = e end
    for _, e in ipairs(own) do page.items[#page.items + 1] = e end
    if #own == 0 then page.title = getText("IGUI_RVFRadial_Ground") end
    page.groundBuilt = true
    everything(page, page.whole)
end

function Gather.page(player, target)
    local page = { title = nil, items = {}, target = target, dropped = {} }
    local square = target.square
    local object = target.object

    if target.seated then
        page.title = nameOf(player:getVehicle())
        page.items = Gather.vehicleRadial(player, nil, true)
        page.whole = page.items
    elseif object and instanceof(object, "BaseVehicle") then
        page.title = nameOf(object)
        if target.viewpoint and ViewpointInteract and ViewpointInteract.harvestVehicle then
            local got = viewpointHarvest(function() return ViewpointInteract.harvestVehicle(player, object) end)
            if got then page.items, page.viewpointTarget, page.title = got.actions, got.target, got.title or page.title end
        end
        local aimedAtThing = #page.items > 0 and page.title ~= nameOf(object)
        if #page.items == 0 then page.items = Gather.vehicleRadial(player, object, false) end
        page.extra = page.items
        square = square or object:getSquare()
        local whole, why = Gather.wholeMenu(player, Gather.objectsOn(square), square, object)
        page.whole, page.why = whole or {}, why
        page.items = vehicleItems(page, page.items, groupNamed(whole, nameOf(object)), aimedAtThing)
        everything(page, whole)
    elseif target.viewpoint and ViewpointInteract and ViewpointInteract.harvest and object then
        local got, why = viewpointHarvest(function() return ViewpointInteract.harvest(player, object) end)
        if got then
            page.items, page.viewpointTarget, page.title, page.whole = got.actions, got.target, titleFromGame(got), got.whole
            everything(page, got.whole)
        else
            page.why = why
        end
    elseif target.viewpoint and ViewpointGround and ViewpointGround.harvest and square and target.ground then
        local got, why = viewpointHarvest(function() return ViewpointGround.harvest(player, square) end)
        if got then
            page.viewpointTarget, page.title, page.whole = got.target, got.title, got.whole
        else
            page.why = why
        end
        if not page.whole then page.whole = Gather.wholeMenu(player, Gather.objectsOn(square, object), square) end
        groundPage(page, player, square, got)
    end

    if #page.items == 0 and not target.seated and square and not (object and instanceof(object, "BaseVehicle")) then
        local whole, why = Gather.wholeMenu(player, Gather.objectsOn(square, object), square)
        if whole then
            page.items, page.whole, page.raw = whole, whole, true
        else
            page.why = page.why or why
        end
    end

    addAboardActions(page, player)

    local provided = providerItems(target, player)
    page.extra = joined(provided, page.extra or {})
    page.items = joined(provided, page.items)
    page.title = page.title or nameOf(object) or (square and getText("IGUI_RVFRadial_Here")) or ""
    page.kind = target.seated and ("seat " .. page.title) or page.title
    page.picture = Gather.picture(target)
    page.own = page.items
    local seen = page.dropped
    page.flat = R.Learn.flatten(page.whole or page.items, nil, R.Learn.flatten(page.extra, nil, nil, seen), seen)
    return R.Learn.arrange(page)
end

local function runThroughViewpoint(entry, page, player)
    local VI = ViewpointInteract
    local actions, target = VI.actions, VI.target
    VI.actions = { entry }
    VI.target = page.viewpointTarget or { square = page.target.square, object = page.target.object }
    local ok, err = pcall(VI.run, player, 1, entry.side)
    VI.actions, VI.target = actions, target
    return ok, err
end

function Gather.run(entry, page, player)
    if not entry or not entry.enabled then return end
    local ok, err
    if entry.run then
        ok, err = pcall(entry.run, player, page.target)
    elseif not entry.fn then
        return
    elseif page.target.viewpoint and ViewpointInteract and ViewpointInteract.run then
        ok, err = runThroughViewpoint(entry, page, player)
    else
        if entry.menu then ISContextMenu.globalPlayerContext = player:getPlayerNum() end
        ok, err = pcall(entry.fn, unpack(entry.args, 1, entry.n or #entry.args))
    end
    if not ok then R.log("action '" .. tostring(entry.name) .. "' failed: " .. tostring(err)) end
end
