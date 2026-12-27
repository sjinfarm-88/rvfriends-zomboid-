require "RVFRadial/Core"
require "RVFRadial/Topics"

local R = RVFRadial
local Learn = { counts = {}, marks = {}, loaded = false }
R.Learn = Learn

local FILE = "RVFRadial_usage.txt"
local PROMOTE_AT = 3

local function clean(text)
    return (tostring(text or ""):gsub("[\t\r\n]", " "))
end

local function key(kind, name)
    return clean(kind) .. "\t" .. clean(name)
end

local function storage()
    if not getModStorage then return nil end
    local ok, store = pcall(getModStorage)
    return ok and store or nil
end

function Learn.load()
    if Learn.loaded then return end
    Learn.loaded = true
    local store = storage()
    if not store then return end
    local ok, reader = pcall(store.reader, store, FILE)
    if not ok or not reader then return end
    while true do
        local line = reader:readLine()
        if not line then break end
        local kind, name, count, mark = line:match("^(.-)\t(.-)\t(%d+)\t(%a*)$")
        if kind then
            local k = kind .. "\t" .. name
            Learn.counts[k] = tonumber(count)
            if mark ~= "" then Learn.marks[k] = mark end
        end
    end
    reader:close()
end

function Learn.save()
    local store = storage()
    if not store then return end
    local ok, writer = pcall(store.writer, store, FILE)
    if not ok or not writer then return end
    local keys = {}
    for k in pairs(Learn.counts) do keys[k] = true end
    for k in pairs(Learn.marks) do keys[k] = true end
    for k in pairs(keys) do
        writer:write(k .. "\t" .. tostring(Learn.counts[k] or 0) .. "\t" .. (Learn.marks[k] or "") .. "\n")
    end
    writer:close()
end

function Learn.reset()
    Learn.loaded = true
    Learn.counts, Learn.marks = {}, {}
    Learn.save()
end

function Learn.count(kind, name)
    Learn.load()
    return Learn.counts[key(kind, name)] or 0
end

function Learn.mark(kind, name)
    Learn.load()
    return Learn.marks[key(kind, name)]
end

function Learn.used(kind, name)
    Learn.load()
    local k = key(kind, name)
    Learn.counts[k] = (Learn.counts[k] or 0) + 1
    Learn.save()
end

function Learn.toggle(kind, name, mark)
    Learn.load()
    local k = key(kind, name)
    if Learn.marks[k] == mark then Learn.marks[k] = nil else Learn.marks[k] = mark end
    Learn.save()
    return Learn.marks[k]
end

function Learn.nameOf(entry)
    return tostring(entry.label or entry.name)
end

local function flatten(entries, path, category, out)
    for _, e in ipairs(entries) do
        if e.children then
            if not e.listing then flatten(e.children, path .. " > " .. Learn.nameOf(e), category, out) end
        else
            out[#out + 1] = setmetatable({ path = path, category = category }, { __index = e })
        end
    end
    return out
end

local function append(list, more)
    for _, e in ipairs(more) do list[#list + 1] = e end
    return list
end

-- Pinned actions lead their category. Ones picked often come out of their folder. Hidden ones wait in a folder under More.
local function arrangeCategory(page, category, hidden)
    local pinned, shown, often, direct = {}, {}, {}, {}
    for _, e in ipairs(page.sorted[category]) do
        local mark = not e.children and Learn.mark(page.kind, e.name)
        if mark == "hide" then
            hidden[#hidden + 1] = e
        else
            local list = mark == "pin" and pinned or shown
            list[#list + 1] = e
        end
        if not e.children then direct[tostring(e.name)] = true end
    end
    for _, e in ipairs(page.flat) do
        if e.category == category and not direct[tostring(e.name)] then
            if Learn.mark(page.kind, e.name) == "pin" then
                pinned[#pinned + 1] = e
            elseif Learn.count(page.kind, e.name) >= PROMOTE_AT then
                often[#often + 1] = e
            end
        end
    end
    return append(append(pinned, often), shown)
end

function Learn.arrange(page)
    page.flat = {}
    for _, category in ipairs(R.Topics.categories) do
        flatten(page.sorted[category.id], getText("IGUI_RVFRadial_Category_" .. category.id), category.id, page.flat)
    end
    page.shown = {}
    local hidden = {}
    for _, category in ipairs(R.Topics.categories) do page.shown[category.id] = arrangeCategory(page, category.id, hidden) end
    local more = page.shown.more
    if page.whole and #page.whole > 0 then
        more[#more + 1] = { name = getText("IGUI_RVFRadial_Everything"), children = page.whole, enabled = true, listing = true, picture = "list" }
    end
    if #hidden > 0 then
        more[#more + 1] = { name = getText("IGUI_RVFRadial_Hidden", #hidden), children = hidden, enabled = true, listing = true, picture = "searchoff" }
    end
    return page
end

function Learn.search(page, text)
    local want = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "" then return nil end
    local starts, inside = {}, {}
    for _, e in ipairs(page.flat or {}) do
        local name = Learn.nameOf(e):lower()
        if name:find(want, 1, true) == 1 then
            starts[#starts + 1] = e
        elseif name:find(want, 1, true) or e.path:lower():find(want, 1, true) then
            inside[#inside + 1] = e
        end
    end
    return append(starts, inside)
end
