local G = dofile("tools/lua-tests/game.lua")

local fromServer, toServer, halo = {}, {}, {}
function triggerEvent(name, module, command, args)
    if name == "OnServerCommand" then fromServer[#fromServer + 1] = { module = module, command = command, args = args } end
end
function sendClientCommand(player, module, command, args) toServer[#toServer + 1] = { module = module, command = command, args = args } end
HaloTextHelper = { addText = function(_, text) halo[#halo + 1] = text end }
function getTexture(name) return name end

local modData, broken, hasWiperParts = {}, false, true
local windshield = {
    isInventoryItemUninstalled = function() return broken end,
    getWindow = function() return nil end,
}
local vehicle = {
    getId = function() return 7 end,
    getModData = function() return modData end,
    getScript = function() return "script" end,
    getPartById = function(_, id)
        if id == "Windshield" then return windshield end
        if hasWiperParts and (id == "VPW_WiperD" or id == "VPW_WiperP") then return {} end
    end,
}
local inCar = true
local player = { getVehicle = function() return inCar and vehicle or nil end, getPlayerNum = function() return 0 end }

VPWindshield = { WIPERS = { "VPW_WiperD", "VPW_WiperP" }, bodyOf = function() return { glass = {} } end }

local menu = { slices = {}, open = false }
function menu:clear() self.slices = {} end
function menu:isReallyVisible() return self.open end
function menu:addSlice(text, texture, command, a1, a2) self.slices[#self.slices + 1] = { text = text, command = { command, a1, a2 } } end
function getPlayerRadialMenu() return menu end
ISVehicleMenu = {
    showRadialMenu = function(p)
        menu:clear()
        if menu.open then menu.open = false return end
        menu:addSlice("Exit", nil, nil, p)
        menu.open = true
    end,
}
local _require = require
function require(name) if name ~= "Vehicles/ISUI/ISVehicleMenu" then return _require(name) end end

dofile("installer/RVFriendsWiperMenu/42/media/lua/client/RVFriendsWiperMenu.lua")

local function open()
    menu.open = false
    ISVehicleMenu.showRadialMenu(player)
end
local function slice(prefix)
    for _, s in ipairs(menu.slices) do if s.text:sub(1, #prefix) == prefix then return s end end
end
local function pick(s) s.command[1](s.command[2], s.command[3]) end

open()
G.same(menu.slices[1].text, "Exit", "the game's own slices stay first")
G.same(slice("Wipers: ").text, "Wipers: Auto", "a car the wipers never touched shows Auto")
G.check(slice("Wash windshield") ~= nil, "a wash slice")

pick(slice("Wipers: "))
G.same(#fromServer, 1, "single player: the slice hands the wiper mod the message its server would send")
G.same(fromServer[1].module, "VPWindshield", "to the wiper mod")
G.same(fromServer[1].command, "mode", "a mode change")
G.same(fromServer[1].args.mode, 2, "Auto goes to Slow")
G.same(fromServer[1].args.id, 7, "for this car")
G.same(halo[#halo], "Wipers: Slow", "the player is told")

modData.VPW_mode = 3
open()
G.same(slice("Wipers: ").text, "Wipers: Fast", "the slice reads the mode the wiper mod keeps on the car")
pick(slice("Wipers: "))
G.same(fromServer[2].args.mode, 0, "Fast goes to Off")

pick(slice("Wash windshield"))
G.same(fromServer[3].command, "wash", "the wash slice runs the washer")

G.client = true
open()
pick(slice("Wipers: "))
G.same(#toServer, 1, "multiplayer: the slice sends the message the wiper key sends")
G.same(toServer[1].command, "mode", "a mode change")
G.same(#fromServer, 3, "and leaves the reply to the server")
G.client = false

ISVehicleMenu.showRadialMenu(player)
G.same(#menu.slices, 0, "V on an open menu closes it and adds nothing")

broken = true
open()
G.same(slice("Wipers: ").text, "Wipers: windshield missing or broken", "a missing windshield says so")
G.check(slice("Wipers: ").command[1] == nil, "and does nothing")
G.check(slice("Wash windshield") == nil, "no wash without a windshield")
broken = false

hasWiperParts = false
open()
G.check(slice("Wipers: ") == nil, "no wiper slices on a vehicle with no wipers")
hasWiperParts = true

inCar = false
local s = { command = { RVFriendsWiperMenu.nextMode, player, vehicle } }
local before = #fromServer
pick(s)
G.same(#fromServer, before, "a slice picked after leaving the car does nothing")
inCar = true

local wrapped = ISVehicleMenu.showRadialMenu
RVFriendsWiperMenu.install()
G.check(ISVehicleMenu.showRadialMenu == wrapped, "installing twice wraps the menu once")

G.finish()
