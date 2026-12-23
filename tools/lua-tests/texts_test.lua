local G = dofile("tools/lua-tests/game.lua")

-- The game turns %1 into %1$s and hands every text to Java's String.format, where a lone % is an error
local function plainPercent(text)
    return text:gsub("%%%%", ""):gsub("%%%d", ""):find("%", 1, true) ~= nil
end

G.same(plainPercent("Chance: %1%"), true, "the check finds a lone percent sign")
G.same(plainPercent("Chance: %1%%, %2 left"), false, "the check passes a doubled one and the numbered places")

local texts, broken = 0, {}
local pipe = io.popen("find mods -path '*/Translate/EN/*.json' | sort")
for path in pipe:lines() do
    for line in io.lines(path) do
        local key, text = line:match('^%s*"([^"]+)"%s*:%s*"(.*)"')
        if key then
            texts = texts + 1
            if plainPercent(text) then broken[#broken + 1] = path .. " " .. key end
        end
    end
end
pipe:close()
G.check(texts > 1000, texts .. " English texts of our mods read")
G.same(table.concat(broken, "\n"), "", "none has a percent sign that the game's formatter stumbles over")
G.finish()
