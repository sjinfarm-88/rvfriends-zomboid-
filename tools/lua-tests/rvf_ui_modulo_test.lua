local G = dofile("tools/lua-tests/game.lua")

local function read(path)
    local file = io.open(path, "rb")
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

local function longBracketEnd(text, at)
    local level = text:match("^%[(=*)%[", at)
    if not level then return nil end
    local close = text:find("]" .. level .. "]", at, true)
    return close and close + #level + 1 or #text
end

local function quoteEnd(text, at)
    local quote = text:sub(at, at)
    local stop = at + 1
    while stop <= #text and text:sub(stop, stop) ~= quote do
        if text:sub(stop, stop) == "\\" then stop = stop + 1 end
        stop = stop + 1
    end
    return stop
end

local function codeOnly(text)
    local out, at = {}, 1
    while at <= #text do
        local c = text:sub(at, at)
        local stop
        if text:sub(at, at + 1) == "--" then
            stop = longBracketEnd(text, at + 2) or (text:find("\n", at, true) or #text + 1) - 1
        elseif c == "[" then
            stop = longBracketEnd(text, at)
        elseif c == '"' or c == "'" then
            stop = quoteEnd(text, at)
        end
        if stop then
            out[#out + 1] = (text:sub(at, stop):gsub("[^\n]", " "))
            at = stop + 1
        else
            out[#out + 1] = c
            at = at + 1
        end
    end
    return table.concat(out)
end

local function rawRemainders(path, text)
    local found, line = {}, 0
    for code in (codeOnly(text) .. "\n"):gmatch("(.-)\n") do
        line = line + 1
        if code:find("%", 1, true) then found[#found + 1] = path .. ":" .. line end
    end
    return found
end

local function gameRemainder(a, b)
    local whole = a / b
    whole = whole < 0 and math.ceil(whole) or math.floor(whole)
    return a - whole * b
end

G.same(-20 % 360, 340, "in ordinary Lua the remainder of a negative number is positive")
G.same(gameRemainder(-20, 360), -20, "the game's Lua (KahluaThread.primitiveMath) cuts the division off towards zero, so there it stays negative")
G.same(gameRemainder(725, 360), 5, "for positive numbers the two agree, which is why tests outside the game do not see the difference")

local sample = 'a = "50%" .. [[ 10 % 3 ]] -- 7 % 2\nb = c % d\n--[[ e % f\n g % h ]] i = \'%d\'\nj = k[1] % 2'
G.same(table.concat(rawRemainders("sample", sample), " "), "sample:2 sample:5", "the check looks at code only, not at text in quotes or comments")

Keyboard = { KEY_TAB = 15 }
dofile("mods/Interface/RVFUI/42/media/lua/client/RVFUI/Core.lua")
local floorMod = RVFUI.floorMod
G.same(floorMod(-20, 360) .. " " .. floorMod(725, 360) .. " " .. floorMod(-1, 8) .. " " .. floorMod(360, 360), "340 5 7 0",
    "UI.floorMod gives the remainder Lua promises, whatever the sign")
G.same(math.abs(floorMod(-6 + math.pi, 2 * math.pi) - math.pi - (2 * math.pi - 6)) < 1e-9, true, "so an angle past the west seam wraps the short way round")

local files = output("find mods/Interface/RVFUI -name '*.lua' | sort")
local raw = {}
for _, path in ipairs(files) do
    for _, where in ipairs(rawRemainders(path, read(path))) do raw[#raw + 1] = where end
end
G.check(#files > 15, #files .. " RVF UI Lua files read")
G.same(table.concat(raw, " "), "", "RVF UI takes every remainder through UI.floorMod and never with the % operator")

local function wideText(path, text)
    local found, line = {}, 0
    for row in (text .. "\n"):gmatch("(.-)\n") do
        line = line + 1
        local wide = row:find("[\128-\255]") ~= nil
        for digits in row:gmatch("\\(%d%d?%d?)") do
            if tonumber(digits) > 127 then wide = true end
        end
        if wide then found[#found + 1] = path .. ":" .. line end
    end
    return found
end
G.same(table.concat(wideText("sample", 'a = "plain"\nb = "caf\195\169"\nc = "\\226\\128\\148"\nd = "\\n"\ne = "\\10\\200"'), " "), "sample:2 sample:3 sample:5",
    "the text check finds letters past plain ASCII and escapes that make them")
local wide = {}
for _, path in ipairs(files) do
    for _, where in ipairs(wideText(path, read(path))) do wide[#wide + 1] = where end
end
G.same(table.concat(wide, " "), "", "RVF UI text is plain ASCII: the game's strings are Java strings, so a byte past 127 is not the letter it was in the file")

G.finish()
