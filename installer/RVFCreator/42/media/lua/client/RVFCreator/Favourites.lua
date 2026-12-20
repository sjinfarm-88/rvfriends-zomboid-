require "RVFCreator/Core"

local C = RVFCreator
local F = {}
C.Favourites = F

F.FILE = "RVFCreator_favourites.txt"
F.RECENT = 12

local function storage()
    if not getModStorage then return nil end
    local ok, store = pcall(getModStorage)
    return ok and store or nil
end

local function prefixOf(key)
    return key:match("^([^:]+):") or ""
end

function F.load()
    if F.data then return F.data end
    F.data = { starred = {}, recent = {} }
    local store = storage()
    local ok, reader = false, nil
    if store then ok, reader = pcall(store.reader, store, F.FILE) end
    if not ok or not reader then return F.data end
    local line = reader:readLine()
    while line do
        local kind, key = line:match("^(%a)\t(.+)$")
        if kind == "f" then F.data.starred[key] = true end
        if kind == "r" then
            local p = prefixOf(key)
            F.data.recent[p] = F.data.recent[p] or {}
            table.insert(F.data.recent[p], key)
        end
        line = reader:readLine()
    end
    reader:close()
    return F.data
end

function F.save()
    local store = storage()
    if not store or not F.data then return false end
    local ok, writer = pcall(store.writer, store, F.FILE)
    if not ok or not writer then return false end
    local keys = {}
    for key in pairs(F.data.starred) do table.insert(keys, key) end
    table.sort(keys)
    for _, key in ipairs(keys) do writer:write("f\t" .. key .. "\n") end
    for _, list in pairs(F.data.recent) do
        for _, key in ipairs(list) do writer:write("r\t" .. key .. "\n") end
    end
    writer:close()
    return true
end

function F.starred(key)
    return key ~= nil and F.load().starred[key] == true
end

function F.toggle(key)
    local d = F.load()
    d.starred[key] = not d.starred[key] or nil
    F.save()
    return d.starred[key] == true
end

function F.used(key)
    local d = F.load()
    local p = prefixOf(key)
    local list = d.recent[p] or {}
    for i = #list, 1, -1 do
        if list[i] == key then table.remove(list, i) end
    end
    table.insert(list, 1, key)
    while #list > F.RECENT do table.remove(list) end
    d.recent[p] = list
    F.save()
end

function F.recent(prefix)
    return F.load().recent[prefix] or {}
end

return F
