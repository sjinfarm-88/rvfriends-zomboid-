RVFCreator = RVFCreator or {}
local C = RVFCreator
if C.install then return end

C.version = "2.6.2"
C.options = { enabled = false }

C.color = {
    bg = { r = 0.055, g = 0.06, b = 0.05 },
    panel = { r = 0.085, g = 0.09, b = 0.075 },
    row = { r = 0.13, g = 0.135, b = 0.115 },
    rowHover = { r = 0.19, g = 0.19, b = 0.16 },
    line = { r = 0.24, g = 0.24, b = 0.20 },
    select = { r = 0.30, g = 0.19, b = 0.08 },
    accent = { r = 0.94, g = 0.54, b = 0.16 },
    text = { r = 0.93, g = 0.92, b = 0.88 },
    dim = { r = 0.64, g = 0.63, b = 0.57 },
    faint = { r = 0.42, g = 0.42, b = 0.37 },
    good = { r = 0.60, g = 0.88, b = 0.52 },
    bad = { r = 1.00, g = 0.58, b = 0.50 },
    elf = { r = 0.20, g = 0.79, b = 0.75 },
    ink = { r = 0.10, g = 0.06, b = 0.02 },
}

function C.log(text)
    print("[RVFCreator] " .. tostring(text))
end

function C.logWindow(name, open)
    C.log(name .. (open and " opened" or " closed"))
end

local SANDBOX = { "StartingInjuries", "StartingMood", "StartingPockets", "PocketWeight", "PocketItemWeight", "MirrorEdit", "MirrorNeedsTools" }

function C.logMenuSettings()
    C.log(C.version .. " loaded, fullCreator=" .. tostring(C.enabled()))
end

function C.logGameSettings()
    local vars, out = SandboxVars and SandboxVars.RVFCreator or {}, {}
    for _, name in ipairs(SANDBOX) do out[#out + 1] = name .. "=" .. tostring(vars[name]) end
    C.log(C.version .. " in game, " .. table.concat(out, " "))
end

function C.text(key, fallback, ...)
    local t = getTextOrNull and getTextOrNull(key, ...)
    if t then return t end
    t = fallback or key
    for i, v in ipairs({ ... }) do t = t:gsub("%%" .. i, tostring(v)) end
    return t
end

local function readOptions()
    local api = PZAPI and PZAPI.ModOptions
    local opts = api and api:getOptions("RVFCreator")
    local tick = opts and opts:getOption("fullCreator")
    if tick and tick.getValue then C.options.enabled = tick:getValue() == true end
end

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFCreator", "RVF Creator")
    opts:addTickBox("fullCreator", C.text("UI_RVFCreator_optFull", "Use the full RVF creator instead of the game's"), false)
    opts.apply = readOptions
end

function C.enabled()
    readOptions()
    return C.options.enabled
end

function C.isMainCreator(panel)
    local ms = MainScreen and MainScreen.instance
    return ms ~= nil and panel == ms.charCreationProfession
end

function C.install()
    if C.installed or not CharacterCreationProfession then return end
    C.installed = true
    local original = CharacterCreationProfession.setVisible
    CharacterCreationProfession.setVisible = function(self, visible, joypadData, ...)
        if visible and not joypadData and not C.opening and C.isMainCreator(self) and C.enabled() then
            original(self, true, joypadData, ...)
            ISPanelJoypad.setVisible(self, false)
            local ok, err = pcall(C.Screen.open)
            if ok then return end
            C.log("could not open, using the game's screens: " .. tostring(err))
            original(self, true, joypadData, ...)
            return
        end
        return original(self, visible, joypadData, ...)
    end
end

Events.OnGameBoot.Add(C.install)
Events.OnGameBoot.Add(C.logMenuSettings)
Events.OnGameStart.Add(C.logGameSettings)
Events.OnMainMenuEnter.Add(C.install)
