require "RVFUI/Core"

local UI = RVFUI
UI.Inventory = UI.Inventory or {}
if UI.Inventory.Model then return end

local Model = {}
UI.Inventory.Model = Model

Model.categories = {
    { id = "all", title = "All" },
    { id = "starred", title = "Starred" },
    { id = "weapons", title = "Weapons" },
    { id = "ammo", title = "Ammo and mags" },
    { id = "wear", title = "Wear" },
    { id = "food", title = "Food and drink" },
    { id = "medical", title = "Medical" },
    { id = "tools", title = "Tools" },
    { id = "materials", title = "Materials" },
    { id = "books", title = "Books" },
    { id = "other", title = "Other" },
}
Model.categoryOrder = {}
for i, c in ipairs(Model.categories) do Model.categoryOrder[c.id] = i end

local byDisplay = {
    Weapon = "weapons", WeaponCrafted = "weapons", WeaponImprovised = "weapons", WeaponPart = "weapons",
    BrokenWeapon = "weapons", Explosives = "weapons",
    Ammo = "ammo",
    Clothing = "wear", Accessory = "wear", ProtectiveGear = "wear", Bag = "wear", Container = "wear", Appearance = "wear",
    Food = "food", Water = "food", WaterContainer = "food",
    FirstAid = "medical", Bandage = "medical", Wound = "medical",
    Tool = "tools", VehicleMaintenance = "tools", Electronics = "tools", Gardening = "tools", Camping = "tools",
    Fishing = "tools", Trapping = "tools", LightSource = "tools", FireSource = "tools", Communications = "tools",
    Household = "tools", Cooking = "tools", Security = "tools", Paint = "tools", Sports = "tools", Instrument = "tools",
    Material = "materials", RecipeResource = "materials", Junk = "materials", AnimalPart = "materials",
    Literature = "books", SkillBook = "books", Cartography = "books",
}

local cache = {}

local function classify(item)
    local display = item:getDisplayCategory() or ""
    local direct = byDisplay[display]
    if direct then return direct end
    local base = display:match("^(.-)Weapon$")
    if base and base ~= "" and byDisplay[base] then return byDisplay[base] end
    if instanceof(item, "HandWeapon") then return "weapons" end
    local okA, maxAmmo = pcall(item.getMaxAmmo, item)
    if okA and type(maxAmmo) == "number" and maxAmmo > 0 then return "ammo" end
    if instanceof(item, "Clothing") or instanceof(item, "InventoryContainer") then return "wear" end
    if instanceof(item, "Food") then return "food" end
    if instanceof(item, "Literature") then return "books" end
    return "other"
end

function Model.categoryOf(item)
    local key = item:getFullType()
    local c = cache[key]
    if not c then
        local ok, result = pcall(classify, item)
        c = ok and result or "other"
        cache[key] = c
    end
    return c
end

local function fromPage(page, player, refresh, nested)
    local out = {}
    if not page then return out end
    if refresh and page.refreshBackpacks then pcall(page.refreshBackpacks, page) end
    for _, button in ipairs(page.backpacks or {}) do
        local container = button.inventory
        if container then
            table.insert(out, {
                container = container,
                title = button.name or container:getType(),
                icon = button.image,
                floor = container:getType() == "floor",
                locked = button.onclick == nil,
            })
        end
    end
    return out
end

local MAX_DEPTH = 3

local function addNested(out, entry, seen, depth)
    if depth > MAX_DEPTH or entry.floor or entry.locked then return end
    local items = entry.container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if instanceof(item, "InventoryContainer") then
            local inner = item:getInventory()
            if inner and not seen[inner] then
                seen[inner] = true
                local child = { container = inner, title = item:getName(), icon = item:getTex(), depth = depth }
                table.insert(out, child)
                addNested(out, child, seen, depth + 1)
            end
        end
    end
end

local function withNested(list)
    local seen, out = {}, {}
    for _, e in ipairs(list) do seen[e.container] = true end
    for _, e in ipairs(list) do
        table.insert(out, e)
        addNested(out, e, seen, (e.depth or 0) + 1)
    end
    return out
end

function Model.containers(player, side, refresh)
    local pn = player:getPlayerNum()
    if side == "you" then
        local list = fromPage(getPlayerInventory(pn), player, refresh)
        if #list == 0 then list = { { container = player:getInventory(), title = "Main" } } end
        list[1].main = true
        return withNested(list)
    end
    local list = fromPage(getPlayerLoot(pn), player, refresh)
    if isClient() then return list end
    return withNested(list)
end

local function stateKey(item)
    local parts = ""
    local okM, max = pcall(item.getConditionMax, item)
    if okM and type(max) == "number" and max > 0 then
        local c = item:getCondition()
        if c ~= max then parts = parts .. "|c" .. tostring(c) end
    end
    if instanceof(item, "InventoryContainer") and item:getInventory():getItems():size() > 0 then
        parts = parts .. "|bag" .. tostring(item:getID())
    end
    local okA, maxAmmo = pcall(item.getMaxAmmo, item)
    if okA and type(maxAmmo) == "number" and maxAmmo > 0 then
        parts = parts .. "|a" .. tostring(item:getCurrentAmmoCount())
    end
    return parts
end

local function stateOf(player, item)
    if player:isPrimaryHandItem(item) or player:isSecondaryHandItem(item) then return "held" end
    if player:isEquippedClothing(item) then return "worn" end
    if player:isAttachedItem(item) then return "attached" end
    return nil
end

function Model.matches(group, category, search)
    if category == "starred" then
        if not group.favorite then return false end
    elseif category ~= "all" and group.category ~= category then
        return false
    end
    if search and search ~= "" then
        return string.find(group.lowerName, search, 1, true) ~= nil
    end
    return true
end

function Model.collect(player, entries)
    local groups, order, counts = {}, {}, {}
    for _, c in ipairs(Model.categories) do counts[c.id] = 0 end
    for _, entry in ipairs(entries) do
        if not entry.locked then
            local items = entry.container:getItems()
            for i = 0, items:size() - 1 do
                local item = items:get(i)
                if not item:isHidden() then
                    local state = stateOf(player, item)
                    local name = item:getName()
                    local key = (state or "") .. "|" .. item:getFullType() .. "|" .. name .. stateKey(item)
                    local g = groups[key]
                    if not g then
                        local category = Model.categoryOf(item)
                        g = { key = key, items = {}, name = name, lowerName = string.lower(name), first = item,
                              weight = 0, category = category, state = state, favorite = false }
                        groups[key] = g
                        table.insert(order, g)
                        counts[category] = (counts[category] or 0) + 1
                        counts.all = counts.all + 1
                    end
                    table.insert(g.items, item)
                    g.weight = g.weight + item:getUnequippedWeight()
                    if item:isFavorite() and not g.favorite then
                        g.favorite = true
                        counts.starred = counts.starred + 1
                    end
                end
            end
        end
    end
    return order, counts
end

local sorters = {
    name = function(a, b) return a.name < b.name end,
    weight = function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        return a.name < b.name
    end,
    category = function(a, b)
        local ca, cb = Model.categoryOrder[a.category] or 99, Model.categoryOrder[b.category] or 99
        if ca ~= cb then return ca < cb end
        return a.name < b.name
    end,
}
Model.sortModes = { "category", "name", "weight" }
Model.sortTitles = { category = "Sort: category", name = "Sort: name", weight = "Sort: weight" }

function Model.filter(groups, category, search, sortMode)
    local out = {}
    local needle = search and string.lower(search) or ""
    for _, g in ipairs(groups) do
        if Model.matches(g, category, needle) then table.insert(out, g) end
    end
    local sorter = sorters[sortMode] or sorters.category
    table.sort(out, function(a, b)
        if (a.state ~= nil) ~= (b.state ~= nil) then return a.state ~= nil end
        return sorter(a, b)
    end)
    return out
end

function Model.weightLine(player, side, entry)
    if side == "you" and (entry == nil or entry.main) then
        return player:getInventoryWeight(), player:getMaxWeight()
    end
    if entry == nil then return nil, nil end
    local c = entry.container
    return c:getCapacityWeight(), c:getEffectiveCapacity(player)
end

local function number(item, name)
    local fn = item[name]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, item)
    if ok and type(v) == "number" then return v end
    return nil
end

local function literatureRead(player, item)
    if not ISInventoryPane or not ISInventoryPane.isLiteratureRead then return true end
    local ok, read = pcall(ISInventoryPane.isLiteratureRead, ISInventoryPane, player, item)
    return not ok or read
end

function Model.badges(player, item)
    local tags = {}
    local ok, broken = pcall(item.isBroken, item)
    if ok and broken then table.insert(tags, { text = "broken", kind = "warn" }) end
    local maxAmmo = number(item, "getMaxAmmo")
    if maxAmmo and maxAmmo > 0 then
        table.insert(tags, { text = (number(item, "getCurrentAmmoCount") or 0) .. "/" .. maxAmmo, kind = "ammo" })
    end
    local okL, lit = pcall(item.IsLiterature, item)
    if okL and lit and not literatureRead(player, item) then table.insert(tags, { text = "unread", kind = "books" }) end
    local condition
    local maxCond = number(item, "getConditionMax")
    if maxCond and maxCond > 0 then
        local c = (number(item, "getCondition") or maxCond) / maxCond
        if c < 1 then condition = c end
        if c > 0 and c < 0.35 then table.insert(tags, { text = "low", kind = "warn" }) end
    end
    local fill
    local okF, fc = pcall(item.getFluidContainer, item)
    if okF and fc then
        local cap = fc:getCapacity()
        if cap and cap > 0 then fill = fc:getAmount() / cap end
    end
    return tags, condition, fill
end

local function diff(label, mine, theirs)
    if not mine or not theirs then return nil end
    local d = mine - theirs
    if math.abs(d) < 0.05 then return label .. " same" end
    return string.format("%s %s%.1f", label, d > 0 and "+" or "", d)
end

function Model.compare(player, item)
    if instanceof(item, "HandWeapon") then
        local other = player:getPrimaryHandItem()
        if not other or other == item or not instanceof(other, "HandWeapon") then return nil end
        local parts = { diff("damage", number(item, "getMaxDamage"), number(other, "getMaxDamage")),
                        diff("range", number(item, "getMaxRange"), number(other, "getMaxRange")) }
        return "vs " .. other:getDisplayName() .. ": " .. table.concat(parts, ", "), other
    end
    if instanceof(item, "Clothing") then
        local okL, location = pcall(item.getBodyLocation, item)
        if not okL or not location then return nil end
        local okW, other = pcall(player.getWornItem, player, location)
        if not okW or not other or other == item or not instanceof(other, "Clothing") then return nil end
        local parts = { diff("bite", number(item, "getBiteDefense"), number(other, "getBiteDefense")),
                        diff("scratch", number(item, "getScratchDefense"), number(other, "getScratchDefense")) }
        return "vs worn " .. other:getDisplayName() .. ": " .. table.concat(parts, ", "), other
    end
    return nil
end
