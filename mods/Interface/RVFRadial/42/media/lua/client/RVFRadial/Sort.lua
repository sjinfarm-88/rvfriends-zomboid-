require "RVFRadial/Core"
require "RVFRadial/Topics"

-- Sorts what the game, other mods and the thing looked at offer into the eight categories.

local R = RVFRadial
local Topics = R.Topics
local Sort = {}
R.Sort = Sort

-- The names of these say what they do without the name of the submenu they come from.
local CLEAR = {}
for picture in ("drink bed sleep ground door lock window curtain ladder climb rope walk corpse shovel axe grass glass fish hammer"):gmatch("%S+") do
    CLEAR[picture] = true
end

-- Long rows of the same action, one for each item, go into one folder.
local BUNDLES = { clothes = "IGUI_RVFRadial_WashOne", grab = "IGUI_RVFRadial_Grab", barricade = "IGUI_RVFRadial_Barricade" }
local BUNDLE_FROM = 4
local FOLDER_FROM = 3

local function sameWords(a, b)
    if a == b then return true end
    if #a > #b then a, b = b, a end
    local after = b:sub(#a + 1, #a + 2)
    return b:sub(1, #a) == a and (after == " (" or after == " [")
end
Sort.sameWords = sameWords

local function offered(names, name)
    for _, placed in ipairs(names) do
        if sameWords(placed, name) then return true end
    end
    return false
end

function Sort.groupNamed(entries, name)
    for _, e in ipairs(entries or {}) do
        if e.children and e.name == name then return e.children end
    end
    return {}
end

local function eachLeaf(entries, visit)
    for _, e in ipairs(entries) do
        if e.children then eachLeaf(e.children, visit) else visit(e) end
    end
end

local Sorter = {}
Sorter.__index = Sorter

function Sorter:put(entry)
    local list = self.sorted[entry.category]
    list[#list + 1] = entry
end

-- from: what an action nothing is known about takes over from the thing or submenu it belongs to.
-- Viewpoint and the coach list the actions of the thing looked at without the name of its submenu.
function Sorter:addLeaf(entry, folder, from)
    local name = tostring(entry.name)
    local full = folder and (folder .. ": " .. name) or name
    local known = folder == self.title and name or full
    if offered(self.placed, known) then return end
    self.placed[#self.placed + 1] = known
    Topics.describe(entry, from)
    if known ~= name and not CLEAR[entry.picture] and not name:lower():find(folder:lower(), 1, true) then entry.label = full end
    self:put(entry)
end

local function survey(folder)
    local found = { leaves = 0, known = 0 }
    eachLeaf(folder.children, function(leaf)
        found.leaves = found.leaves + 1
        local picture = Topics.ofGame(leaf)
        if not picture then return end
        found.known = found.known + 1
        found.mixed = found.mixed or (found.picture ~= nil and found.picture ~= picture)
        found.picture = found.picture or picture
        found.category = found.category or Topics.holds(picture)
    end)
    return found
end

function Sorter:allPlaced(folder)
    local all = true
    eachLeaf(folder.children, function(leaf) all = all and offered(self.placed, tostring(leaf.name)) end)
    return all
end

function Sorter:addFolder(folder)
    if tostring(folder.name) == self.vehicle then return end
    local found = survey(folder)
    if found.known == 0 and self:allPlaced(folder) then return end
    if found.leaves == 1 or (found.known > 0 and (found.mixed or found.leaves < FOLDER_FROM)) then
        local picture, category = Topics.of(folder)
        self:addAll(folder.children, tostring(folder.name), { picture = picture, category = found.category or category })
    else
        folder.picture = found.picture
        self:put(Topics.describe(folder))
    end
end

function Sorter:addAll(entries, folder, from)
    for _, e in ipairs(entries) do
        if e.children then self:addFolder(e) else self:addLeaf(e, folder, from) end
    end
end

local function shortName(name)
    return (name:gsub("^[^:]+: ", ""):gsub("^Wash ", ""))
end

local function forEverything(name)
    name = name:lower()
    return name:find("all ", 1, true) ~= nil or name:find("every ", 1, true) ~= nil
end

local function bundled(entries)
    local count, out, folders = {}, {}, {}
    local function belongs(e)
        return not e.children and BUNDLES[e.picture] and not forEverything(tostring(e.name))
    end
    for _, e in ipairs(entries) do
        if belongs(e) then count[e.picture] = (count[e.picture] or 0) + 1 end
    end
    for _, e in ipairs(entries) do
        if belongs(e) and count[e.picture] >= BUNDLE_FROM then
            local folder = folders[e.picture]
            if not folder then
                folder = { name = getText(BUNDLES[e.picture]), picture = e.picture, category = e.category, enabled = true, children = {} }
                folders[e.picture] = folder
                out[#out + 1] = folder
            end
            e.label = shortName(tostring(e.name))
            folder.children[#folder.children + 1] = e
        else
            out[#out + 1] = e
        end
    end
    return out
end

-- The category of the thing looked at: that of its main action, or of its first one that is known.
local function contextOf(page)
    if page.context then return page.context end
    local first
    local function look(e)
        local _, category = Topics.of(e)
        first = first or category
        return category
    end
    for _, e in ipairs(page.aimed) do
        local category = look(e)
        if category and e.first then return category end
    end
    if not first then eachLeaf(page.near or {}, look) end
    return first or page.usual or (#page.aimed > 0 and "more" or nil)
end

local function firstFilled(sorted)
    for _, category in ipairs(Topics.categories) do
        if #sorted[category.id] > 0 then return category.id end
    end
    return "more"
end

function Sort.page(page)
    Topics.refresh()
    local sorter = setmetatable({ sorted = {}, placed = {}, vehicle = page.vehicleName, title = page.title }, Sorter)
    for _, category in ipairs(Topics.categories) do sorter.sorted[category.id] = {} end
    local context = contextOf(page)
    local own = { category = not page.target.seated and context or nil }
    for _, e in ipairs(page.aimed) do
        if e.children then sorter:put(Topics.describe(e, own)) else sorter:addLeaf(e, nil, own) end
    end
    sorter:addAll(Sort.groupNamed(page.whole, page.vehicleName))
    sorter:addAll(page.whole or {})
    sorter:addAll(page.always or {})
    for _, category in ipairs(Topics.categories) do sorter.sorted[category.id] = bundled(sorter.sorted[category.id]) end
    if not context or #sorter.sorted[context] == 0 then context = firstFilled(sorter.sorted) end
    page.sorted, page.context = sorter.sorted, context
end
