RVFCreator = RVFCreator or {}
local C = RVFCreator
if C.install then return end

C.version = "1.0.0"
C.options = { enabled = true }

C.color = {
    bg = { r = 0.06, g = 0.055, b = 0.05 },
    panel = { r = 0.10, g = 0.095, b = 0.09 },
    row = { r = 0.16, g = 0.15, b = 0.14 },
    rowHover = { r = 0.21, g = 0.19, b = 0.17 },
    line = { r = 0.23, g = 0.21, b = 0.18 },
    select = { r = 0.29, g = 0.19, b = 0.09 },
    accent = { r = 0.95, g = 0.55, b = 0.15 },
    text = { r = 0.92, g = 0.91, b = 0.88 },
    dim = { r = 0.62, g = 0.60, b = 0.56 },
    faint = { r = 0.40, g = 0.38, b = 0.35 },
    good = { r = 0.62, g = 0.89, b = 0.56 },
    bad = { r = 1.00, g = 0.60, b = 0.54 },
    elf = { r = 0.18, g = 0.78, b = 0.75 },
}

function C.log(text)
    print("[RVFCreator] " .. tostring(text))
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
    local tick = opts and opts:getOption("enabled")
    if tick and tick.getValue then C.options.enabled = tick:getValue() == true end
end

if PZAPI and PZAPI.ModOptions then
    local opts = PZAPI.ModOptions:create("RVFCreator", "RVF Creator")
    opts:addTickBox("enabled", C.text("UI_RVFCreator_optEnabled", "Use the RVF character creator"), true)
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
Events.OnMainMenuEnter.Add(C.install)
