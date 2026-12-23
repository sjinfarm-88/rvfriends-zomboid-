local ourMods = dofile("tools/lua-tests/our_mods.lua")
local text = assert(io.open("tools/hook-rules.json")):read("*a")
local failed, rules = 0, 0

local function check(what, ok)
    if not ok then failed = failed + 1; print("  FAIL  " .. what) end
end

local function exists(path)
    local file = io.open(path)
    if file then file:close() end
    return file ~= nil
end

for fix, file in text:gmatch('"fix"%s*:%s*"([^"]+)",%s*"file"%s*:%s*"([^"]+)"') do
    rules = rules + 1
    local folder = ourMods.folder(fix)
    check(fix .. " is a mod of ours in mods/", folder ~= nil)
    check(fix .. " has " .. file .. " (the name must match its case)", exists((folder or "") .. "/42/" .. file))
end
for needs in text:gmatch('"needs"%s*:%s*"([^"]+)"') do
    check("companion " .. needs .. " is a mod of ours", ourMods.folder(needs) ~= nil)
end

check("the rules were read (" .. rules .. ")", rules >= 40)
check("no rule names an old RVFriends mod", not text:find('"RVFriends'))
check("no rule names Recoil & ADS's own code (its licence)", not text:find('"target"%s*:%s*"ProjectViewpointADS"'))
print(failed == 0 and ("hook rules: " .. rules .. " rules, every fix and file is in the repo") or "hook rules: FAILED")
os.exit(failed == 0 and 0 or 1)
