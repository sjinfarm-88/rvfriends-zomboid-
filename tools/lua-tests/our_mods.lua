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

return ourMods
