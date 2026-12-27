local ourMods = { all = {} }

local pipe = io.popen("ls mods/*/*/42/mod.info")
for path in pipe:lines() do
    local folder, section, id = path:match("^(mods/([^/]+)/([^/]+))/42/mod%.info$")
    ourMods.all[#ourMods.all + 1] = { folder = folder, section = section, id = id }
end
pipe:close()

function ourMods.folder(id)
    for _, mod in ipairs(ourMods.all) do
        if mod.id == id then return mod.folder end
    end
end

local bigFiles = {}
local function bigFilesOf(id)
    if not bigFiles[id] then
        bigFiles[id] = {}
        local list = io.open("installer/models/" .. id .. ".txt")
        for line in list and list:lines() or function() end do
            local path = line:match("^file %x+ %d+ %d+ %d+ %d+ (.+)$")
            if path then bigFiles[id][path] = true end
        end
        if list then list:close() end
    end
    return bigFiles[id]
end

function ourMods.has(id, path)
    local file = io.open((ourMods.folder(id) or "") .. "/" .. path, "rb")
    if file then file:close() end
    return file ~= nil or bigFilesOf(id)[path] == true
end

return ourMods
