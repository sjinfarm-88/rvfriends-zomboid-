require "RVFUI/Core"
require "RVFUI/ScreenLayout"

local UI = RVFUI
if UI.HubClear then return end

-- Other mods' screen pieces shine through Interface's screens: away while one is open, back when it closes
local Clear = { hidden = {}, pieces = {}, nextLook = 0 }
UI.HubClear = Clear

local LOOK_MS = 500
local WHAT = "pieces behind the screen"
local PARTS = { "Indicator", "PRPGE", "LuaDigitalWatchUI", "NEQ_ToggleButton", "EBAActionBar", "UnderGround_MiningModeHUD",
    "UnderGround_CanaryHUD", "UnderGround_DepthMeter" }

function Clear.isPiece(el, t)
    if t ~= nil and (t == UI.ScreenLayout.body() or t == getPlayerHotbar(0)) or el == UIManager.getSpeedControls() then return true end
    local kind = t and t.Type
    if type(kind) ~= "string" then return false end
    for _, part in ipairs(PARTS) do if string.find(kind, part, 1, true) then return true end end
    return false
end

function Clear.find()
    local list, found = UIManager.getUI(), {}
    for i = 0, list:size() - 1 do
        local el = list:get(i)
        if Clear.isPiece(el, el:getTable()) then found[#found + 1] = el end
    end
    return found
end

function Clear.hide(now)
    if now >= Clear.nextLook then
        Clear.nextLook = now + LOOK_MS
        Clear.pieces = Clear.find()
    end
    for _, el in ipairs(Clear.pieces) do
        if el:isVisible() then
            el:setVisible(false)
            Clear.hidden[el] = true
        end
    end
end

function Clear.show()
    local hidden = Clear.hidden
    Clear.busy, Clear.hidden, Clear.pieces, Clear.nextLook = false, {}, {}, 0
    for el in pairs(hidden) do el:setVisible(true) end
end

local function update()
    local Hub = ViewpointUI and ViewpointUI.Hub
    local open = Hub ~= nil and Hub.isOpen ~= nil and Hub.isOpen() == true
    if open then
        Clear.busy = true
        Clear.hide(getTimestampMs())
    elseif Clear.busy then
        Clear.show()
    end
end

Events.OnPreUIDraw.Add(function()
    UI.guard(WHAT, update)
    if UI.stopped[WHAT] and Clear.busy then Clear.show() end
end)

return Clear
