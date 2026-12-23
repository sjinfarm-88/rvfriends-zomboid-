require 'RVFPDA_Missions'

RVFPDA = RVFPDA or {}
local R = RVFPDA
local C = { MODULE = 'RVFPDA', marks = {}, marksAsked = 0, symbols = {} }
R.Client = C

local function now() return getTimestampMs() / 1000 end

function C.Text(key, fallback, ...)
    local s = getText('UI_RVFPDA_' .. key, ...)
    if s == 'UI_RVFPDA_' .. key then return fallback end
    return s
end

function C.Ask(command)
    local p = getSpecificPlayer(0)
    if not p then return end
    if isClient() then
        sendClientCommand(p, C.MODULE, command, {})
    elseif R.Server then
        R.Server.Handle(p, command)
    end
end

C.listeners = {}
function C.Listen(command, fn) C.listeners[command] = fn end

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= C.MODULE then return end
    if command == 'Marks' then
        C.marks = {}
        for _, m in ipairs(args.list or {}) do C.marks[#C.marks + 1] = m end
        C.marksVersion = (C.marksVersion or 0) + 1
    end
    local fn = C.listeners[command]
    if fn then fn(args) end
end)

Events.EveryTenMinutes.Add(function()
    if C.marksVersion or C.marksAsked >= 6 then return end
    C.marksAsked = C.marksAsked + 1
    C.Ask('Marks')
end)

local function clearSymbols(map)
    local api = map and map.mapAPI and map.mapAPI:getSymbolsAPIv2()
    if api then
        for _, s in ipairs(C.symbols) do pcall(function() api:removeSymbol(s) end) end
    end
    C.symbols = {}
    C.drawn = nil
end

function C.DrawMarks(map)
    if C.drawn == C.marksVersion then return end
    clearSymbols(map)
    C.drawn = C.marksVersion
    local api = map.mapAPI:getSymbolsAPIv2()
    for _, m in ipairs(C.marks) do
        local s = api:addTexture(m.kind == 'vehicle' and 'Target' or 'Star', m.x, m.y)
        s:setUserDefined(false)
        s:setRGBA(0.35, 0.85, 1, 1)
        s:setAnchor(0.5, 0.5)
        s:setScale(ISMap and ISMap.SCALE or 0.666)
        C.symbols[#C.symbols + 1] = s
    end
end

if ISWorldMap and not ISWorldMap.rvfriendsPDA then
    ISWorldMap.rvfriendsPDA = true
    local render, close = ISWorldMap.render, ISWorldMap.close
    ISWorldMap.render = function(self, ...)
        local r = render(self, ...)
        pcall(C.DrawMarks, self)
        return r
    end
    ISWorldMap.close = function(self, ...)
        pcall(clearSymbols, self)
        return close(self, ...)
    end
end

local function pdaOpen()
    local ui = RPGSkillTreeUI and RPGSkillTreeUI.instance
    return ui and ui._pda and ui._pda.phase == 'ready' and not ui._pdaRemoved and ui or nil
end
C.PdaOpen = pdaOpen

function C.OpenPDA(p)
    if RPGSkillTreeUI and RPGSkillTreeUI.instance then return end
    local ok, H = pcall(require, 'PRPGE_StandaloneHUD')
    if ok and type(H) == 'table' and H.Open then
        H.Open()
    elseif RPGSkillTreeUI and RPGSkillTreeUI.open then
        RPGSkillTreeUI.open(p)
    end
end

-- A page waits hidden until the PDA has finished opening; the PDA then shows it on its screen.
C.waiting = nil
function C.OpenPage(kind)
    local p = getSpecificPlayer(0)
    if not p then return end
    if PRPGE_PDAMode and not PRPGE_PDAMode.Available(p) then
        HaloTextHelper.addText(p, C.Text('NoPDA', 'No working Survivor PDA'))
        return
    end
    C.OpenPDA(p)
    local page = R.Pages and R.Pages.Get(kind)
    if not page then return end
    C.waiting = { page = page, until_ = now() + 10 }
end

Events.OnTick.Add(function()
    local w = C.waiting
    if not w then return end
    if pdaOpen() then
        w.page.openedAt = now()
        w.page:setVisible(true)
        w.page:bringToTop()
        C.waiting = nil
    elseif now() > w.until_ then
        C.waiting = nil
    end
end)

local function isPDA(item)
    return item and item.getFullType and item:getFullType() == 'Base.PRPGE_SurvivorPDA'
end

Events.OnFillInventoryObjectContextMenu.Add(function(playerNum, context, items)
    local found = nil
    for _, e in ipairs(items) do
        local item = e
        if type(e) == 'table' and e.items then item = e.items[1] end
        if isPDA(item) then found = item end
    end
    if not found then return end
    context:addOption(C.Text('MenuConvoy', 'PDA: Convoy'), nil, function() C.OpenPage('convoy') end)
    context:addOption(C.Text('MenuCrew', 'PDA: Crew board'), nil, function() C.OpenPage('crew') end)
end)

return C
