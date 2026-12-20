require "ISUI/ISUIElement"
require "ISUI/ISContextMenu"
require "RVFUI/Core"
require "RVFUI/Theme"

local UI = RVFUI
local Theme = UI.Theme
local C = Theme.color
if UI.Status then return end

local Status = {}
UI.Status = Status

local READ_MS = 250
local FILE = "RVFUI_status.txt"
local PAD = 10
local BAR_W = 300
local RING = 46
local RING_COLS = 5
local RING_SEGMENTS = 40
local CELL_W = 64

Status.FINE, Status.WARN, Status.ALARM = 0.25, 0.5, 0.75
Status.layouts = { "bars", "rings", "strip" }
Status.layoutNames = { bars = "Bars", rings = "Rings", strip = "Strip" }

local function clamp(v) return math.max(0, math.min(1, v)) end

local function num(f)
    local ok, v = pcall(f)
    return ok and type(v) == "number" and v or nil
end

local function rawStat(player, name)
    return num(function() return player:getStats():get(CharacterStat[name]) end)
end

local function normStat(player, name)
    local v = rawStat(player, name)
    if not v then return nil end
    local e = CharacterStat[name]
    local lo = num(function() return e:getMinimumValue() end) or 0
    local hi = num(function() return e:getMaximumValue() end) or 1
    if hi <= lo then return clamp(v) end
    return clamp((v - lo) / (hi - lo))
end

local function need(name)
    return function(p)
        local v = normStat(p, name)
        if v then return { fill = 1 - v, bad = v } end
    end
end

local function ailment(name)
    return function(p)
        local v = normStat(p, name)
        if v then return { fill = v, bad = v } end
    end
end

local function nutrient(getter)
    return function(p)
        local v = num(function() return p:getNutrition()[getter](p:getNutrition()) end)
        if v then return { fill = clamp((v + 500) / 1500), bad = v < 0 and clamp(-v / 500) or 0, text = tostring(math.floor(v + 0.5)) } end
    end
end

local function readHealth(p)
    local v = num(function() return p:getBodyDamage():getHealth() end)
    if v then return { fill = clamp(v / 100), bad = clamp(1 - v / 100), text = tostring(math.floor(v + 0.5)) } end
end

local function readStamina(p)
    local v = rawStat(p, "ENDURANCE")
    if v then return { fill = clamp(v), bad = clamp(1 - v) } end
end

local function readLoad(p)
    local weight, max = num(function() return p:getInventoryWeight() end), num(function() return p:getMaxWeight() end)
    if not weight or not max or max <= 0 then return nil end
    local ratio = weight / max
    return { fill = clamp(ratio), bad = clamp((ratio - 0.5) / 0.6), text = string.format("%.1f/%g", weight, max) }
end

local function readTemperature(p)
    local t = rawStat(p, "TEMPERATURE")
    if t then return { fill = clamp((t - 20) / 22), bad = clamp(math.abs(t - 37) / 2), text = string.format("%.1fC", t) } end
end

local function readSickness(p)
    local v = normStat(p, "SICKNESS")
    local seen = num(function() return p:getBodyDamage():getApparentInfectionLevel() end)
    if not v and not seen then return nil end
    v = math.max(v or 0, clamp((seen or 0) / 100))
    return { fill = v, bad = v }
end

local function readStress(p)
    local v = normStat(p, "STRESS")
    if not v then return nil end
    v = clamp(v + (num(function() return p:getStats():getNicotineStress() end) or 0))
    return { fill = v, bad = v }
end

local function readCold(p)
    local v = num(function() return p:getBodyDamage():getColdStrength() end)
    if v then v = clamp(v / 100) return { fill = v, bad = v } end
end

local function readCalories(p)
    local v = num(function() return p:getNutrition():getCalories() end)
    if v then return { fill = clamp((v + 2200) / 5900), bad = v < 0 and clamp(-v / 2200) or 0, text = tostring(math.floor(v + 0.5)) } end
end

local function readWeight(p)
    local v = num(function() return p:getNutrition():getWeight() end)
    if v then return { fill = clamp((v - 35) / 95), bad = clamp((math.abs(v - 80) - 5) / 15), text = string.format("%.0f kg", v) } end
end

local function readGrime(p)
    local visual = p.getHumanVisual and p:getHumanVisual()
    local parts = num(function() return BloodBodyPartType.MAX:index() end)
    if not visual or not parts or parts <= 0 then return nil end
    local sum = 0
    for i = 0, parts - 1 do
        local part = BloodBodyPartType.FromIndex(i)
        sum = sum + (num(function() return visual:getBlood(part) end) or 0) + (num(function() return visual:getDirt(part) end) or 0)
    end
    local v = clamp(sum / (parts * 2))
    return { fill = v, bad = v * 0.6 }
end

local function readBlood(p)
    local B = RVFBody
    if not B or not B.Client or not B.bloodPct then return nil end
    local ok, rec = pcall(B.Client.get, p)
    if not ok or not rec then return nil end
    local v = clamp(B.bloodPct(rec))
    local ml = rec.blood and rec.blood.ml or B.BLOOD_FULL
    return { fill = v, bad = clamp((1 - v) / 0.4), text = tostring(math.floor(ml + 0.5)) .. " ml" }
end

local function col(r, g, b) return { r = r, g = g, b = b } end

Status.stats = {
    { id = "health", title = "Health", short = "HP", color = col(0.44, 0.81, 0.40), read = readHealth, keep = true },
    { id = "food", title = "Food", short = "FOO", color = col(0.88, 0.64, 0.23), read = need("HUNGER"), keep = true },
    { id = "water", title = "Water", short = "H2O", color = col(0.35, 0.65, 0.90), read = need("THIRST"), keep = true },
    { id = "energy", title = "Energy", short = "NRG", color = col(0.73, 0.55, 0.94), read = need("FATIGUE"), keep = true },
    { id = "stamina", title = "Stamina", short = "STA", color = col(0.80, 0.80, 0.75), read = readStamina, keep = true },
    { id = "load", title = "Load", short = "KG", color = C.accent, read = readLoad, keep = true },
    { id = "blood", title = "Blood", short = "BLD", color = col(0.80, 0.20, 0.22), read = readBlood },
    { id = "temperature", title = "Body temp", short = "TMP", color = col(0.95, 0.70, 0.35), read = readTemperature },
    { id = "pain", title = "Pain", short = "PAI", color = col(0.90, 0.40, 0.35), read = ailment("PAIN") },
    { id = "sickness", title = "Sickness", short = "SIC", color = col(0.55, 0.75, 0.30), read = readSickness },
    { id = "foodSickness", title = "Food sickness", short = "FSK", color = col(0.65, 0.70, 0.25), read = ailment("FOOD_SICKNESS") },
    { id = "poison", title = "Poison", short = "POI", color = col(0.45, 0.85, 0.45), read = ailment("POISON") },
    { id = "cold", title = "Cold", short = "CLD", color = col(0.60, 0.80, 0.95), read = readCold },
    { id = "panic", title = "Panic", short = "PAN", color = col(0.95, 0.55, 0.45), read = ailment("PANIC") },
    { id = "stress", title = "Stress", short = "STR", color = col(0.85, 0.50, 0.60), read = readStress },
    { id = "unhappiness", title = "Unhappiness", short = "SAD", color = col(0.50, 0.55, 0.80), read = ailment("UNHAPPINESS") },
    { id = "boredom", title = "Boredom", short = "BOR", color = col(0.60, 0.60, 0.65), read = ailment("BOREDOM") },
    { id = "discomfort", title = "Discomfort", short = "DIS", color = col(0.75, 0.55, 0.45), read = ailment("DISCOMFORT") },
    { id = "anger", title = "Anger", short = "ANG", color = col(0.90, 0.30, 0.25), read = ailment("ANGER") },
    { id = "wetness", title = "Wetness", short = "WET", color = col(0.40, 0.60, 0.95), read = ailment("WETNESS") },
    { id = "drunk", title = "Drunk", short = "ALC", color = col(0.80, 0.60, 0.30), read = ailment("INTOXICATION") },
    { id = "grime", title = "Blood and dirt", short = "DRT", color = col(0.60, 0.45, 0.35), read = readGrime },
    { id = "calories", title = "Calories", short = "CAL", color = col(0.90, 0.75, 0.35), read = readCalories },
    { id = "weight", title = "Body weight", short = "BMI", color = col(0.70, 0.70, 0.60), read = readWeight },
    { id = "proteins", title = "Proteins", short = "PRO", color = col(0.85, 0.50, 0.45), read = nutrient("getProteins") },
    { id = "carbs", title = "Carbs", short = "CRB", color = col(0.85, 0.75, 0.45), read = nutrient("getCarbohydrates") },
    { id = "fat", title = "Fat", short = "FAT", color = col(0.90, 0.85, 0.55), read = nutrient("getLipids") },
}

Status.byId = {}
for _, s in ipairs(Status.stats) do Status.byId[s.id] = s end

local DEFAULT_SHOWN = { "health", "food", "water", "energy", "stamina", "load", "blood", "temperature", "pain", "sickness", "panic", "stress", "cold", "poison", "foodSickness" }

function Status.defaults()
    local shown = {}
    for _, id in ipairs(DEFAULT_SHOWN) do shown[id] = true end
    return { x = 16, y = 16, layout = "bars", hideFine = true, shown = shown }
end

Status.settings = Status.defaults()

function Status.encode(s)
    local ids = {}
    for _, st in ipairs(Status.stats) do if s.shown[st.id] then ids[#ids + 1] = st.id end end
    return {
        "x=" .. math.floor(s.x), "y=" .. math.floor(s.y), "layout=" .. s.layout,
        "hideFine=" .. (s.hideFine and "1" or "0"), "shown=" .. table.concat(ids, ","),
    }
end

function Status.decode(lines)
    local s = Status.defaults()
    for _, line in ipairs(lines) do
        local k, v = tostring(line):match("^(%w+)=(.*)$")
        if k == "x" or k == "y" then s[k] = tonumber(v) or s[k]
        elseif k == "layout" and Status.layoutNames[v] then s.layout = v
        elseif k == "hideFine" then s.hideFine = v == "1"
        elseif k == "shown" then
            s.shown = {}
            for id in v:gmatch("[^,]+") do if Status.byId[id] then s.shown[id] = true end end
        end
    end
    return s
end

function Status.save()
    local ok, writer = pcall(getFileWriter, FILE, true, false)
    if not ok or not writer then return end
    for _, line in ipairs(Status.encode(Status.settings)) do writer:writeln(line) end
    writer:close()
end

function Status.load()
    local ok, reader = pcall(getFileReader, FILE, false)
    if not ok or not reader then return end
    local lines = {}
    local line = reader:readLine()
    while line do
        lines[#lines + 1] = line
        line = reader:readLine()
    end
    reader:close()
    Status.settings = Status.decode(lines)
end

function Status.level(bad)
    if bad >= Status.ALARM then return "alarm" end
    if bad >= Status.WARN then return "warn" end
    if bad >= Status.FINE then return "watch" end
    return "fine"
end

function Status.read(player, settings)
    local rows = {}
    for _, st in ipairs(Status.stats) do
        if settings.shown[st.id] then
            local ok, v = pcall(st.read, player)
            if ok and v then
                v.stat = st
                v.level = Status.level(v.bad or 0)
                v.text = v.text or tostring(math.floor(v.fill * 100 + 0.5))
                if st.keep or not settings.hideFine or v.level ~= "fine" then rows[#rows + 1] = v end
            end
        end
    end
    return rows
end

local Panel = ISUIElement:derive("RVFUIStatus")
Status.Panel = Panel

function Panel:new(pn)
    local s = Status.settings
    local o = ISUIElement.new(self, s.x, s.y, BAR_W, 40)
    o.pn = pn
    o.rows = {}
    o.nextRead = 0
    o.fontH = Theme.fontHeight(UIFont.Small)
    return o
end

function Panel:read()
    local player = getSpecificPlayer(self.pn)
    if not player or player:isDead() then
        self.rows = {}
        return
    end
    self.rows = Status.read(player, Status.settings)
    local ok24, use24 = pcall(function() return getCore():getOptionClock24Hour() end)
    local okT, hours = pcall(function() return getGameTime():getTimeOfDay() end)
    self.clock = okT and UI.HUD and UI.HUD.clockText(hours, ok24 and use24) or nil
end

function Panel:size()
    local n = #self.rows
    local layout = Status.settings.layout
    local head = self.clock and (self.fontH + 4) or 0
    if layout == "rings" then
        local cols = math.min(n, RING_COLS)
        local rows = math.ceil(n / RING_COLS)
        return math.max(BAR_W * 0.6, PAD * 2 + cols * (RING + 8)), PAD * 2 + head + rows * (RING + self.fontH + 6)
    elseif layout == "strip" then
        return PAD * 2 + (n + (self.clock and 1 or 0)) * CELL_W, PAD * 2 + self.fontH * 2 + 6
    end
    return BAR_W, PAD * 2 + head + n * (self.fontH + 6)
end

function Panel:place()
    local w, h = self:size()
    self:setWidth(w)
    self:setHeight(h)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    self:setX(math.max(0, math.min(sw - w, Status.settings.x)))
    self:setY(math.max(0, math.min(sh - h, Status.settings.y)))
end

function Panel:prerender()
    local now = getTimestampMs()
    if now >= self.nextRead then
        self.nextRead = now + READ_MS
        self:read()
        if not self.moving then self:place() end
    end
    if #self.rows == 0 then return end
    Theme.panel(self, Theme.tex.inner, 0, 0, self.width, self.height, 0.92)
end

function Panel:colour(row)
    if row.level == "alarm" then
        local pulse = 0.55 + 0.45 * math.abs(math.sin(getTimestampMs() / 250))
        return C.warn, pulse
    elseif row.level == "warn" then
        return C.accent, 1
    end
    return row.stat.color, 1
end

function Panel:drawBars()
    local y = PAD
    if self.clock then
        Theme.text(self, self.clock, PAD + 4, y, C.text)
        y = y + self.fontH + 4
    end
    local bx = 112
    local bw = self.width - bx - 70
    for _, row in ipairs(self.rows) do
        local c, a = self:colour(row)
        Theme.text(self, row.stat.title, PAD + 4, y, row.level == "fine" and C.dim or C.text)
        local by = y + math.floor((self.fontH - 8) / 2)
        self:drawRect(bx, by, bw, 8, 0.9, 0.17, 0.16, 0.14)
        self:drawRect(bx, by, math.floor(bw * row.fill + 0.5), 8, a, c.r, c.g, c.b)
        Theme.textRight(self, row.text, self.width - PAD - 4, y, row.level == "fine" and C.text or c)
        y = y + self.fontH + 6
    end
end

function Panel:drawRing(cx, cy, r, fill, c, a)
    local lit = math.floor(fill * RING_SEGMENTS + 0.5)
    for i = 0, RING_SEGMENTS - 1 do
        local angle = -math.pi / 2 + i / RING_SEGMENTS * math.pi * 2
        local px, py = cx + math.cos(angle) * r - 2, cy + math.sin(angle) * r - 2
        if i < lit then
            self:drawRect(px, py, 4, 4, a, c.r, c.g, c.b)
        else
            self:drawRect(px, py, 4, 4, 0.8, 0.22, 0.21, 0.19)
        end
    end
end

function Panel:drawRings()
    local top = PAD
    if self.clock then
        Theme.text(self, self.clock, PAD + 4, top, C.text)
        top = top + self.fontH + 4
    end
    for i, row in ipairs(self.rows) do
        local colIdx, rowIdx = (i - 1) % RING_COLS, math.floor((i - 1) / RING_COLS)
        local x = PAD + colIdx * (RING + 8)
        local y = top + rowIdx * (RING + self.fontH + 6)
        local c, a = self:colour(row)
        self:drawRing(x + RING / 2, y + RING / 2, RING / 2 - 3, row.fill, c, a)
        local value = Theme.fit(row.text, RING - 10)
        Theme.text(self, value, x + (RING - Theme.textWidth(value)) / 2, y + (RING - self.fontH) / 2, C.text)
        Theme.text(self, row.stat.short, x + (RING - Theme.textWidth(row.stat.short)) / 2, y + RING + 2, row.level == "fine" and C.dim or c)
    end
end

function Panel:drawStrip()
    local x = PAD
    if self.clock then
        Theme.text(self, self.clock, x, PAD + self.fontH / 2 + 3, C.text)
        x = x + CELL_W
    end
    for _, row in ipairs(self.rows) do
        local c, a = self:colour(row)
        Theme.text(self, row.stat.short, x, PAD, row.level == "fine" and C.dim or c)
        local bw = CELL_W - 10
        local by = PAD + self.fontH + 1
        self:drawRect(x, by, bw, 4, 0.9, 0.17, 0.16, 0.14)
        self:drawRect(x, by, math.floor(bw * row.fill + 0.5), 4, a, c.r, c.g, c.b)
        Theme.text(self, Theme.fit(row.text, bw), x, by + 6, C.text)
        x = x + CELL_W
    end
end

function Panel:render()
    if #self.rows == 0 then return end
    local layout = Status.settings.layout
    if layout == "rings" then self:drawRings()
    elseif layout == "strip" then self:drawStrip()
    else self:drawBars() end
end

function Panel:onMouseDown(x, y)
    if #self.rows == 0 then return false end
    self.moving = { dx = x, dy = y }
    if self.setCapture then self:setCapture(true) end
    return true
end

function Panel:onMouseMove()
    if not self.moving then return false end
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    self:setX(math.max(0, math.min(sw - self.width, getMouseX() - self.moving.dx)))
    self:setY(math.max(0, math.min(sh - self.height, getMouseY() - self.moving.dy)))
    return true
end
Panel.onMouseMoveOutside = Panel.onMouseMove

function Panel:onMouseUp()
    if not self.moving then return false end
    self.moving = nil
    if self.setCapture then self:setCapture(false) end
    Status.settings.x, Status.settings.y = self:getX(), self:getY()
    Status.save()
    return true
end
Panel.onMouseUpOutside = Panel.onMouseUp

function Status.change(apply)
    apply(Status.settings)
    Status.save()
    if Status.panel then Status.panel.nextRead = 0 end
end

function Status.fillMenu(menu)
    local s = Status.settings
    local layoutMenu = menu:getNew(menu)
    for _, id in ipairs(Status.layouts) do
        local name = Status.layoutNames[id] .. (s.layout == id and "  (on)" or "")
        layoutMenu:addOption(name, nil, function() Status.change(function(t) t.layout = id end) end)
    end
    menu:addSubMenu(menu:addOption("Layout"), layoutMenu)
    local statMenu = menu:getNew(menu)
    for _, st in ipairs(Status.stats) do
        local name = (s.shown[st.id] and "[x] " or "[  ] ") .. st.title
        statMenu:addOption(name, nil, function() Status.change(function(t) t.shown[st.id] = not t.shown[st.id] or nil end) end)
    end
    menu:addSubMenu(menu:addOption("Stats"), statMenu)
    menu:addOption(s.hideFine and "Show stats that are fine" or "Hide stats that are fine", nil,
        function() Status.change(function(t) t.hideFine = not t.hideFine end) end)
    menu:addOption("Reset position and stats", nil, function()
        Status.change(function(t)
            local d = Status.defaults()
            t.x, t.y, t.shown, t.hideFine = d.x, d.y, d.shown, d.hideFine
        end)
    end)
end

function Panel:onRightMouseUp()
    local menu = ISContextMenu.get(self.pn, getMouseX(), getMouseY())
    if menu then Status.fillMenu(menu) end
    return true
end

function Status.ensure()
    if not getSpecificPlayer(0) then return end
    if UI.options.hudBars and not Status.panel then
        Status.load()
        Status.panel = Panel:new(0)
        Status.panel:initialise()
        Status.panel:instantiate()
        Status.panel:addToUIManager()
    elseif not UI.options.hudBars and Status.panel then
        Status.panel:removeFromUIManager()
        Status.panel = nil
    end
end

table.insert(UI.onOptionsApplied, Status.ensure)

return Status
