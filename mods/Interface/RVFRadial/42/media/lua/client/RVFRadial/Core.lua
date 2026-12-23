RVFRadial = RVFRadial or {}
local R = RVFRadial
if R.addProvider then return end

R.version = "1.2.6"
R.providers = {}
R.Icons = {
    walk = "media/ui/emotes/autowalk_on.png",
    sit = "media/ui/emotes/sit_on.png",
    searchOn = "media/ui/foraging/eyeconOn.png",
    searchOff = "media/ui/foraging/eyeconOff.png",
    list = "media/ui/craftingMenus/Icon_List.png",
    more = "media/ui/craftingMenus/Icon_Grid.png",
}
R.options = {
    key = Keyboard.KEY_CAPITAL,
    rightClickCrosshair = false,
    gunsAim = true,
    rightClickFreeCursor = false,
    rightClickIsometric = false,
    closeWhenMoving = true,
    size = 160,
    holdMs = 220,
    deadZone = 55,
}

function R.log(text)
    print("[RVFRadial] " .. tostring(text))
end

local told = {}
function R.once(key, text)
    if told[key] then return end
    told[key] = true
    R.log(text)
end

function R.addProvider(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or type(def.collect) ~= "function" then
        R.log("addProvider needs { id, collect(target, player, add) }")
        return false
    end
    for i = #R.providers, 1, -1 do
        if R.providers[i].id == def.id then table.remove(R.providers, i) end
    end
    def.order = def.order or 100
    table.insert(R.providers, def)
    table.sort(R.providers, function(a, b) return a.order < b.order end)
    return true
end

local OPTION_ORDER = { "size", "holdMs", "deadZone", "closeWhenMoving", "rightClickCrosshair", "gunsAim", "rightClickFreeCursor", "rightClickIsometric" }
local loggedOptions

local function logOptions()
    local parts = { "key=" .. tostring(getKeyName(R.options.key)) }
    for _, id in ipairs(OPTION_ORDER) do parts[#parts + 1] = id .. "=" .. tostring(R.options[id]) end
    local line = R.version .. " settings: " .. table.concat(parts, " ")
    if line ~= loggedOptions then R.log(line) end
    loggedOptions = line
end

local function readOptions()
    local api = PZAPI and PZAPI.ModOptions
    local opts = api and api:getOptions("RVFRadial")
    if not opts then return end
    local function value(id)
        local o = opts:getOption(id)
        if o and o.getValue then return o:getValue() end
    end
    R.options.key = value("key") or R.options.key
    R.options.size = tonumber(value("size")) or R.options.size
    R.options.holdMs = tonumber(value("holdMs")) or R.options.holdMs
    R.options.deadZone = tonumber(value("deadZone")) or R.options.deadZone
    for _, id in ipairs({ "rightClickCrosshair", "gunsAim", "rightClickFreeCursor", "rightClickIsometric", "closeWhenMoving" }) do
        local v = value(id)
        if v ~= nil then R.options[id] = v == true end
    end
    if RVFRadial_ignoreCapsLock then RVFRadial_ignoreCapsLock(R.options.key == Keyboard.KEY_CAPITAL) end
    logOptions()
end
R.readOptions = readOptions

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFRadial", "RVF Radial")
    opts:addKeyBind("key", "Radial menu (hold, flick, let go; or tap and click)", Keyboard.KEY_CAPITAL)
    opts:addSlider("size", "Radial size (%)", 100, 250, 10, 160)
    opts:addSlider("holdMs", "Hold time before letting go picks (ms)", 120, 600, 20, 220)
    opts:addSlider("deadZone", "Centre dead zone (% of the centre circle)", 30, 100, 5, 55)
    opts:addTickBox("rightClickCrosshair", "Right click opens the radial in first and third person", false)
    opts:addTickBox("gunsAim", "With a gun in hand, right click aims instead", true)
    opts:addTickBox("rightClickFreeCursor", "Right click opens the radial while Viewpoint's cursor is free", false)
    opts:addTickBox("rightClickIsometric", "Right click opens the radial in isometric view", false)
    opts:addTickBox("closeWhenMoving", "Close the radial when you walk away or sprint", true)
    opts:addButton("forget", "Forget picks, pins and hides", "The radial forgets what you picked often and every pin and hide",
        function() if R.Learn then R.Learn.reset() end end)
    opts.apply = readOptions
end

Events.OnMainMenuEnter.Add(readOptions)
Events.OnGameStart.Add(readOptions)

local info = getModInfoByID("RVFRadial")
print("[RVFRadial] " .. tostring(info and info:getModVersion()) .. " ready")
