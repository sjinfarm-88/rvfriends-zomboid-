local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Interface/RVFUI/42/media/lua/client/"

local loaded = {}
function require(name)
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFUI/") then dofile(ROOT .. name .. ".lua") end
end

Keyboard = { KEY_TAB = 15, KEY_ESCAPE = 1 }
KeybindId = { TOGGLE_INVENTORY = "inventory", TOGGLE_SKILL_PANEL = "skills", TOGGLE_HEALTH_PANEL = "health", TOGGLE_INFO_PANEL = "info" }
local KEYS = { inventory = 23, skills = 37, health = 35, info = 46 }
function getCore() return { getKey = function(_, id) return KEYS[id] end } end

local modOptions = {}
PZAPI = { ModOptions = {
    create = function(_, id)
        local o = { dict = {} }
        function o:addKeyBind(oid, _, key) self.dict[oid] = { getValue = function() return key end } end
        function o:addTickBox(oid, _, v) self.dict[oid] = { value = v, getValue = function(s) return s.value end } end
        function o:addSlider(oid, _, _, _, _, v) self.dict[oid] = { value = v, getValue = function(s) return s.value end } end
        function o:addComboBox(oid)
            local box = { selected = 1, getValue = function(s) return s.selected end }
            function box:addItem() end
            self.dict[oid] = box
            return box
        end
        function o:getOption(oid) return self.dict[oid] end
        modOptions[id] = o
        return o
    end,
    getOptions = function(_, id) return modOptions[id] end,
} }

local Hub = { tabs = {}, byId = {} }
local VPScreen = {}
local screen = setmetatable({ added = false }, { __index = VPScreen })
function Hub.register(def)
    for i = #Hub.tabs, 1, -1 do if Hub.tabs[i].id == def.id then table.remove(Hub.tabs, i) end end
    Hub.byId[def.id] = def
    table.insert(Hub.tabs, def)
    table.sort(Hub.tabs, function(a, b) return a.order < b.order end)
end
function Hub.isOpen() return screen.added end
function Hub.activeId() return screen.added and screen.activeId or nil end
function VPScreen:switchTo(id)
    if not Hub.byId[id] then return false end
    self.activeId = id
    return true
end
function Hub.open(id, args)
    if not Hub.byId[id] then G.warned = id; return end
    screen.added = true
    screen:switchTo(id, args)
end
function Hub.close() screen.added, screen.activeId = false, nil end
function Hub.toggle(id, args) if Hub.activeId() == id then Hub.close() else Hub.open(id, args) end end
function Hub.reset() Hub.close() end

local function interfaceTab(id, order, keyId)
    return { id = id, label = id, order = order, key = function() return getCore():getKey(KeybindId[keyId]) end, create = function() return {} end }
end
local theirSkills, theirHealth = interfaceTab("skills", 50, "TOGGLE_SKILL_PANEL"), interfaceTab("health", 40, "TOGGLE_HEALTH_PANEL")
Hub.register(interfaceTab("inventory", 10, "TOGGLE_INVENTORY"))
Hub.register(theirHealth)
Hub.register(theirSkills)
Hub.register(interfaceTab("character", 60, "TOGGLE_INFO_PANEL"))

local Legacy = { active = true }
function Legacy.tabForKey(key)
    for name, code in pairs(KEYS) do
        if code == key then return name == "info" and "character" or name end
    end
end

local function pressWhileClosed(key)
    local tab = Legacy.tabForKey(key)
    if not tab then return false end
    if tab == "health" then return "vanilla" end
    if not Hub.isOpen() then Hub.open(tab) end
    return true
end

local function releaseOnScreen(key)
    for _, def in ipairs(Hub.tabs) do
        if def.key and def.key() == key then
            if def.id == screen.activeId then Hub.close() else Hub.open(def.id) end
            return true
        end
    end
    return false
end

local plusWindows = {}
do
    local open, switchTo = Hub.open, VPScreen.switchTo
    function Hub.open(id, args)
        if id == "health" then plusWindows[#plusWindows + 1] = id; Hub.close(); return end
        return open(id, args)
    end
    function VPScreen:switchTo(id, args)
        if id == "health" then plusWindows[#plusWindows + 1] = id; return true end
        return switchTo(self, id, args)
    end
end

ViewpointUI = { Hub = Hub, Legacy = Legacy, UI = { VPScreen = VPScreen } }
local gameInventory = {}
ISInventoryPage = { onKeyPressed = function(key) gameInventory[#gameInventory + 1] = key end }
local player = G.player({ num = 0 })
function player:isDead() return false end
G.players[1] = player
function G.cell:getDrag() return nil end

dofile(ROOT .. "RVFUI/Core.lua")
dofile(ROOT .. "RVFUI/HubBridge.lua")
local UI = RVFUI
local function ourTab(id, order, extra)
    local def = { id = id, title = id, order = order, create = function() return {} end }
    for k, v in pairs(extra or {}) do def[k] = v end
    UI.registerTab(def)
end
ourTab("mapnotes", 30)
ourTab("skills", 40)
ourTab("health", 45)
ourTab("body", 20)
ourTab("implants", 25)
G.fire("OnGameStart")

local function count(id)
    local n = 0
    for _, def in ipairs(Hub.tabs) do if def.id == id then n = n + 1 end end
    return n
end

G.same(Hub.byId.skills == nil and Hub.byId.health == nil, true, "Interface's own Skills and Health icons leave the rail")
G.same(count("rvf_skills") .. " " .. count("rvf_health"), "1 1", "ours stand in their place, once each")
G.same(Hub.byId.rvf_skills.key() .. " " .. Hub.byId.rvf_health.key(), "37 35", "and answer the Skills and Health keys while the screen is open")
G.same(count("rvf_body") + count("rvf_implants"), 0, "RVF Body's two tabs get no tiles of their own: they are pages inside Health")
UI.openTab("implants")
G.same(Hub.activeId(), "rvf_health", "so opening one of them opens Health")
Hub.close()

G.same(pressWhileClosed(KEYS.skills), true, "the Skills key is taken")
G.same(Hub.activeId(), "rvf_skills", "and opens our Skills tab")
releaseOnScreen(KEYS.skills)
G.same(Hub.isOpen(), false, "pressing it again closes the screen")

G.same(pressWhileClosed(KEYS.health), true, "the Health key no longer goes to the game's window")
G.same(Hub.activeId(), "rvf_health", "it opens our Health tab")
G.same(#plusWindows, 0, "Interface: Plus never sees it")
releaseOnScreen(KEYS.skills)
G.same(Hub.activeId(), "rvf_skills", "the Skills key on the open screen switches to our Skills tab")
screen:switchTo("health")
G.same(Hub.activeId() .. " " .. #plusWindows, "rvf_health 0", "a switch to Interface's health id lands on ours")
Hub.close()
Hub.open("skills")
G.same(Hub.activeId(), "rvf_skills", "another mod opening Interface's skills id gets ours")
Hub.toggle("skills")
G.same(Hub.isOpen(), false, "toggling Interface's skills id while ours is up closes it")
G.same(pressWhileClosed(KEYS.info), true, "the Character key is left alone")
G.same(Hub.activeId(), "character", "and still opens Interface's Character tab")
Hub.close()

G.same(Hub.byId.inventory.rvfriends, nil, "Interface keeps its own inventory tab")
G.same(Hub.byId.inventory.key(), KEYS.inventory, "on its own key")
G.fire("OnKeyPressed", 15)
G.same(Hub.activeId(), "inventory", "Tab opens Interface's inventory")
G.fire("OnKeyPressed", 15)
G.same(Hub.isOpen(), false, "Tab again closes the screen, like the inventory key")
Hub.open("rvf_mapnotes")
G.fire("OnKeyPressed", 15)
G.same(Hub.activeId(), "inventory", "on another tab Tab switches to the inventory, like the inventory key")
Hub.open("character")
G.fire("OnKeyPressed", 15)
G.same(Hub.activeId(), "inventory", "from Interface's own tabs too")
Hub.close()
G.same(#gameInventory, 0, "the game's inventory windows stay shut in first and third person")

local tabForKey = Legacy.tabForKey
Legacy.tabForKey = function(key) if key == KEYS.inventory then return nil end return tabForKey(key) end
G.fire("OnKeyPressed", 15)
G.same(Hub.isOpen() and 1 or gameInventory[1], KEYS.inventory, "with Interface set to the game's inventory windows Tab opens those, like the inventory key")
Legacy.tabForKey = tabForKey
gameInventory = {}

Legacy.active = false
G.fire("OnKeyPressed", 15)
G.same(Hub.isOpen() and 1 or gameInventory[1], KEYS.inventory, "in isometric view Tab toggles the game's inventory")
Legacy.active = true
gameInventory = {}

KEYS.inventory = 15
G.fire("OnKeyPressed", 15)
G.same(Hub.isOpen() and 1 or #gameInventory, 0, "with the inventory key also on Tab, Tab is left to the game so it does not toggle twice")
KEYS.inventory = 23

local wrappedOpen = Hub.open
modOptions.RVFUI.dict.takeOverHealthKey.value = false
UI.readOptions()
UI.applyOptions()
G.same(Hub.byId.health, theirHealth, "turning the Health option off gives Interface its Health tab back")
G.same(Hub.byId.rvf_health ~= nil and Hub.byId.rvf_health.key == nil, true, "ours stays on the rail without the key")
G.same(pressWhileClosed(KEYS.health), "vanilla", "the Health key goes back to Interface's own handling")
Hub.open("health")
G.same(plusWindows[1], "health", "and Interface: Plus gets Interface's health id again")
G.same(Hub.open, wrappedOpen, "applying options twice wraps Interface once")

modOptions.RVFUI.dict.takeOverSkillsKey.value = false
UI.readOptions()
UI.applyOptions()
G.same(Hub.byId.skills, theirSkills, "the Skills option off gives Interface its Skills tab back")
Hub.open("skills")
G.same(Hub.activeId(), "skills", "which the skills id opens again")
Hub.close()

modOptions.RVFUI.dict.takeOverSkillsKey.value = true
modOptions.RVFUI.dict.takeOverHealthKey.value = true
UI.readOptions()
UI.applyOptions()
G.same(count("skills") + count("health") .. " " .. count("rvf_skills") + count("rvf_health"), "0 2", "turning both on again takes both over, with no doubles")
G.same(count("rvf_body") + count("rvf_implants"), 0, "and the body pages still have no tiles after the rail is rebuilt")

G.finish()
