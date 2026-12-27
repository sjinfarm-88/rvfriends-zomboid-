local S = dofile("tools/lua-tests/handheld_day.lua")
local G, H, player = S.G, RVFHandheld, S.player
local Rack, Pages, Machine = H.Rack, H.Pages, H.Machine
local PAGES = { "home", "map", "body", "rig", "jobs", "radio", "skills", "shop", "bank", "play", "notes", "set" }
local SCREENS = { { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 3840, 2160 } }

local function inside(box, x, y, w, h)
    return box.left >= x - 1 and box.top >= y - 1 and box.right <= x + w + 1 and box.bottom <= y + h + 1
end

local function meet(a, b)
    return math.min(a.right, b.right) - math.max(a.left, b.left) > 1.5 and math.min(a.bottom, b.bottom) - math.max(a.top, b.top) > 1.5
end

local seen = {}
local function complain(where, what)
    if seen[where .. what] then return end
    seen[where .. what] = true
    G.check(false, where .. ": " .. what)
end

local function look(window, where, name)
    S.draw(window, name)
    local ax, ay = window:getAbsoluteX(), window:getAbsoluteY()
    local glasses = {}
    for id in pairs(H.RACK.glass) do
        local x, y, w, h = Rack.glass(window, id)
        glasses[#glasses + 1] = { id = id, x = ax + x, y = ay + y, w = w, h = h }
    end
    local groups = {}
    for _, shown in ipairs(S.texts) do
        for _, glass in ipairs(glasses) do
            if shown.left < glass.x + glass.w and shown.right > glass.x and shown.top < glass.y + glass.h and shown.bottom > glass.y then
                if shown.ui == window and not inside(shown, glass.x, glass.y, glass.w, glass.h) then complain(where, "\"" .. shown.text .. "\" leaves the " .. glass.id .. " glass") end
                groups[glass.id] = groups[glass.id] or {}
                table.insert(groups[glass.id], shown)
            end
        end
    end
    for _, group in pairs(groups) do
        for i = 1, #group do
            for j = i + 1, #group do
                if group[i].ui == group[j].ui and group[i].ui == window and meet(group[i], group[j]) then complain(where, "\"" .. group[i].text .. "\" lies on \"" .. group[j].text .. "\"") end
            end
        end
    end
    for _, child in ipairs(window.children) do
        if child:getIsVisible() then
            local x, y = child:getAbsoluteX(), child:getAbsoluteY()
            for _, shown in ipairs(S.texts) do
                if shown.ui == window and meet(shown, { left = x, top = y, right = x + child.width, bottom = y + child.height }) then complain(where, "\"" .. shown.text .. "\" lies under a control") end
            end
        end
    end
    return S.cuts
end

local cuts = {}
local function lookAtAll(tag, isPictured)
    local window = H.Window.shown
    for _, page in ipairs(PAGES) do
        for _, key in ipairs(Pages[page].keys) do
            if not key.run then
                window:showPage(page, key.id)
                local name = isPictured and page .. "-" .. key.id or nil
                for _, text in ipairs(look(window, tag .. " " .. page .. "/" .. key.id, name)) do cuts[text] = page .. "/" .. key.id end
            end
        end
    end
end

H.open()
S.wait(2000)
look(H.Window.shown, "before the server answers")
S.sendState({ xp = 0, kills = 0 })
S.answer("jobs", { jobs = {}, trust = {}, cash = 0, jobsDone = 0 })
lookAtAll("empty", os.getenv("HANDHELD_EMPTY") ~= nil)
S.fullDay()
S.wait(2000)
for _, screen in ipairs(SCREENS) do
    S.width, S.height = screen[1], screen[2]
    H.Window.shown:fit()
    lookAtAll(screen[1] .. "x" .. screen[2], screen[1] == 2560 and os.getenv("HANDHELD_EMPTY") == nil)
end
S.width, S.height = 2560, 1440
H.Window.shown:fit()
for _, perk in ipairs(H.PERKS) do
    H.SkillPage.selected = perk
    H.Window.shown:showPage("skills", "totals")
    look(H.Window.shown, "perk " .. perk.id, perk.id == "gun-a0" and "skills-picked" or nil)
end
local names = {}
for name in pairs(H.RACK.hits) do names[#names + 1] = name end
for i, one in ipairs(names) do
    for j = i + 1, #names do
        local a, b = H.RACK.hits[one], H.RACK.hits[names[j]]
        local isShared = a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and a[2] < b[2] + b[4] and b[2] < a[2] + a[4]
        G.check(not isShared, one .. " and " .. names[j] .. " have their own places on the case")
    end
end
for text, where in pairs(cuts) do io.write("cut on ", where, ": ", text, "\n") end
for i, key in ipairs(S.missing) do
    if not seen[key] then G.check(false, "no words for " .. key) end
    seen[key] = i
end
for _, name in ipairs(S.notFound) do G.check(false, "file not found: " .. name) end

return G.finish and G.finish() or nil
