local G = dofile("tools/lua-tests/game.lua")

local function read(path)
    local file = io.open(path, "rb")
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

local function output(command)
    local lines = {}
    local pipe = io.popen(command)
    for line in pipe:lines() do lines[#lines + 1] = line end
    pipe:close()
    return lines
end

local function versionInInfo(text)
    return ("\n" .. text):match("\nmodversion=(%S+)")
end

local function versionInJava(folder)
    local mains = output("find " .. folder .. "/42/src -name Main.java 2>/dev/null")
    if #mains ~= 1 then return nil end
    return read(mains[1]):match('String VERSION = "([^"]+)"')
end

local withJar = 0
for _, info in ipairs(output("ls mods/*/*/42/mod.info")) do
    local text = read(info)
    if ("\n" .. text):find("\njavaJarFile=", 1, true) then
        withJar = withJar + 1
        local folder = info:match("^(.+)/42/mod%.info$")
        local mod = folder:match("[^/]+$")
        local inInfo, inJava = versionInInfo(text), versionInJava(folder)
        G.check(inInfo ~= nil and inInfo == inJava,
            mod .. " is version " .. tostring(inInfo) .. " in its mod.info and " .. tostring(inJava)
                .. " in what its jar prints (VERSION in its Main.java)")
    end
end
G.check(withJar > 0, withJar .. " of our mods carry a jar")

for _, addon in ipairs(output("ls mods/*/*/42/media/viewpoint/addons/*/addon.properties")) do
    local info = addon:match("^(.+/42)/") .. "/mod.info"
    local inInfo, inAddon = versionInInfo(read(info)), ("\n" .. read(addon)):match("\nversion=(%S+)")
    G.check(inInfo ~= nil and inInfo == inAddon,
        addon .. " is version " .. tostring(inAddon) .. " for Viewpoint and " .. tostring(inInfo) .. " in the mod.info")
end

local pinned = {}
local pins = 0
for path, hash in read("tools/check.ps1"):gmatch("'([^'\r\n]+%.jar)' = '(%x+)'") do
    pinned[path:gsub("\\", "/")] = hash:lower()
    pins = pins + 1
end
G.check(pins > 0, pins .. " jars are pinned in $OUR_JARS in tools/check.ps1")

local function sha256(path)
    local line = output("sha256sum '" .. path .. "'")[1] or ""
    return line:match("^(%x+)")
end

local found = {}
for _, path in ipairs(output("find . -name '*.jar' -not -path './.git/*'")) do
    local rel = path:gsub("^%./", "")
    found[rel] = true
    if pinned[rel] then
        G.same(sha256(rel), pinned[rel], rel .. " is the jar pinned in tools/check.ps1, byte for byte")
    else
        G.check(false, rel .. " is a jar that is not pinned in tools/check.ps1")
    end
end
for rel in pairs(pinned) do
    G.check(found[rel], rel .. " is pinned in tools/check.ps1 and is in the repository")
end

G.finish()
