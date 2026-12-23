require "RVFRadial/Core"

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

function Learn.flatten(entries, path, out, seen)
    out, seen = out or {}, seen or {}
    for _, e in ipairs(entries or {}) do
        if e.children then
            Learn.flatten(e.children, path and (path .. " > " .. e.name) or e.name, out, seen)
        elseif not e.more and not e.listing and not seen[e] then
            local id = (path or "") .. "\0" .. tostring(e.name)
            if not seen[id] then
                seen[id] = true
                out[#out + 1] = path and setmetatable({ path = path }, { __index = e }) or e
            end
        end
    end
    return out
end

local function capacity(count)
    return count < 8 and 8 - count or 0
end

function Learn.arrange(page)
    local kind = page.kind
    local pinned, rest, listings, hidden, names = {}, {}, {}, {}, {}
    for _, e in ipairs(page.own or {}) do
        local mark = not e.listing and Learn.mark(kind, e.name)
        if mark == "hide" then
            hidden[#hidden + 1] = e
        elseif e.listing then
            listings[#listings + 1] = e
        else
            if mark == "pin" then pinned[#pinned + 1] = e else rest[#rest + 1] = e end
        end
        names[e.name] = true
    end
    local often = {}
    for _, e in ipairs(page.flat or {}) do
        if not names[e.name] then
            local mark = Learn.mark(kind, e.name)
            if mark == "hide" then
                hidden[#hidden + 1] = e
            elseif mark == "pin" then
                pinned[#pinned + 1] = e
            elseif Learn.count(kind, e.name) >= PROMOTE_AT then
                often[#often + 1] = e
            end
            names[e.name] = true
        end
    end
    table.sort(often, function(a, b) return tostring(a.name) < tostring(b.name) end)
    local shown = {}
    for _, e in ipairs(pinned) do shown[#shown + 1] = e end
    for _, e in ipairs(rest) do shown[#shown + 1] = e end
    local room = capacity(#shown + #listings + (#hidden > 0 and 1 or 0))
    for i = 1, math.min(room, #often) do shown[#shown + 1] = often[i] end
    page.suggest = often[room + 1]
    for _, e in ipairs(listings) do shown[#shown + 1] = e end
    if #hidden > 0 then
        shown[#shown + 1] = { name = getText("IGUI_RVFRadial_Hidden", #hidden), children = hidden, enabled = true, listing = true, icon = R.Icons.list }
    end
    page.items = shown
    return page
end

function Learn.search(page, text)
    local want = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "" then return nil end
    local starts, inside = {}, {}
    for _, e in ipairs(page.flat or {}) do
        local name = tostring(e.name):lower()
        if name:find(want, 1, true) == 1 then
            starts[#starts + 1] = e
        elseif name:find(want, 1, true) or tostring(e.path or ""):lower():find(want, 1, true) then
            inside[#inside + 1] = e
        end
    end
    for _, e in ipairs(inside) do starts[#starts + 1] = e end
    return starts
end
