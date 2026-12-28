require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "RVFHandheld/Bays"
require "RVFHandheld/Pages"
require "RVFHandheld/Portrait"

local H = RVFHandheld
local Look, State, Draw = H.Look, H.State, H.Draw
local Glass, Rack, Bays, Machine, Pages = H.Glass, H.Rack, H.Bays, H.Machine, H.Pages
local C = Glass.color
if H.Device then return end

local MODEL_MS, BOOT_MS, MOST_STEPS_BACK = 250, 900, 20
local DARKEST, LIGHT_GAIN = 0.38, 0.95
local LAMPS_ON, LAMPS_OFF, LAMPS_MS, LAMPS_DIM = 0.40, 0.46, 400, 0.25
local BOX_H, FIELD_SIZE, BLINK_MS, OFF_SCREEN = 40, 25, 1000, -4000

local Device = ISPanel:derive("RVFHandheldDevice")
H.Device = Device

function Device:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.player = player
    o.page, o.tab = "home", Pages.first("home")
    o.hits, o.pressed, o.steps, o.drafts, o.scroll = {}, {}, {}, {}, 0
    return o
end

function Device:logPage()
    if self.loggedPage == self.page then return end
    H.log("PDA " .. (self.loggedPage and "page: " or "opened: ") .. self.page)
    self.loggedPage = self.page
end

function Device:restMouse()
    self.restedAt = self:getMouseX() .. "," .. self:getMouseY()
end

function Device:stale()
    self.model = nil
end

local function leaveField(self)
    local ask = self.asking
    if not ask then return end
    if not ask.text then self.drafts[ask.id] = self.box:getInternalText() end
    self.asking = nil
    self.box:unfocus()
end

local function go(self, page, tab)
    leaveField(self)
    Draw.Hits.clear(self)
    self.page, self.tab = page, tab or Pages.first(page)
    self.rowFrom, self.scroll = 1, 0
    self:stale()
    self:restMouse()
    self:logPage()
    if Pages.asksServer(page) then H.Work.refresh() end
end

function Device:showPage(page, tab)
    self.isQuiet = false
    local last = self.steps[#self.steps]
    if (self.page ~= page or tab and self.tab ~= tab) and not (last and last.page == self.page and last.tab == self.tab) then
        self.steps[#self.steps + 1] = { page = self.page, tab = self.tab }
        if #self.steps > MOST_STEPS_BACK then table.remove(self.steps, 1) end
    end
    go(self, page, tab)
end

function Device:showTab(tab)
    self:showPage(self.page, tab)
end

function Device:goBack()
    if Pages.goBack(self) then
        self:stale()
        return
    end
    self.isQuiet = true
    local step = table.remove(self.steps)
    if step then go(self, step.page, step.tab) else go(self, "home") end
end

function Device:showPlaceOnMap(kind, id, place, thing)
    self:showPage("map")
    H.MapPage.show(kind, id, place, thing)
end

function Device:showPerk(perk)
    H.SkillPage.show(perk)
    self:showPage("skills")
end

function Device:addControls()
    if self.box or not self.controls then return end
    local box = ISTextEntryBox:new("", 0, 0, 100, Look.fontHeight() + 12)
    box:initialise()
    box:instantiate()
    box.onTextChange = function() if self.asking and self.asking.onChange then self.asking.onChange(box:getInternalText() or "") end end
    box.onCommandEntered = function() self:enterText() end
    box.onOtherKey = function(_, key)
        if key ~= Keyboard.KEY_ESCAPE then return end
        box:unfocus()
        if self.onClose then self.onClose() end
    end
    self.box = box
    self.map, self.portrait = H.MapPage.newView(), H.Portrait.new(self.player)
    for _, control in ipairs({ self.map, self.portrait, box }) do
        self.controls.addControl(control)
        control:setVisible(false)
    end
    self.controls.placeControl(box, OFF_SCREEN, 0, box.width, box.height)
end

function Device:ask(ask, x, y, w)
    local box = self.box
    if not box then return end
    self.isAsking = true
    local isNew = not self.asking or self.asking.id ~= ask.id
    if isNew then
        box:setMaxTextLength(ask.most)
        box:setText(ask.text or self.drafts[ask.id] or "")
    end
    self.asking = ask
    if self.wantsTyping or isNew and not self.isQuiet then box:focus() end
    self.wantsTyping = nil
    self:drawField(x, y, w)
end

function Device:drawField(x, y, w)
    local isTyping, text = self.box.javaObject:isFocused(), self.box:getInternalText() or ""
    Glass.rect(self, x, y, w, BOX_H, C.shade)
    Glass.frame(self, x, y, w, BOX_H, 2, isTyping and C.high or C.line)
    local before = Glass.width(self, "body", FIELD_SIZE, text:sub(1, self.box.javaObject:getCursorPos()))
    local shift = math.max(0, before - (w - 28))
    Glass.clip(self, x + 4, y, w - 8, BOX_H)
    if text == "" and not isTyping then Glass.text(self, "body", FIELD_SIZE, self.asking.hint, x + 12, y + 5, C.dark) end
    Glass.text(self, "body", FIELD_SIZE, text, x + 12 - shift, y + 5, C.ink)
    if isTyping and getTimestampMs() % BLINK_MS < BLINK_MS / 2 then Glass.rect(self, x + 13 + before - shift, y + 8, 2.5, BOX_H - 16, C.high) end
    Glass.unclip(self)
    Glass.hit(self, x, y, w, BOX_H, function() self.wantsTyping = true end)
end

function Device:enterText()
    local ask = self.asking
    if not ask or not ask.onEnter then return end
    local text = (self.box:getInternalText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    self.wantsTyping = true
    if text == "" then return end
    self.box:setText("")
    self.drafts[ask.id] = nil
    ask.onEnter(text)
    self:stale()
end

function Device:placeControl(control, x, y, w, h)
    self.isPlaced[control] = true
    self.controls.placeControl(control, Glass.real(self, x, y, w, h))
end

function Device:showControls()
    if not self.box then return end
    self.box:setVisible(self.isAsking == true)
    if not self.isAsking then
        leaveField(self)
        self.wantsTyping = nil
    end
    for _, control in ipairs({ self.map, self.portrait }) do control:setVisible(self.isPlaced[control] == true) end
    if not self.isPlaced[self.map] then self.map:letGo() end
end

function Device:readLight()
    local square = self.player:getCurrentSquare()
    local light = square and H.clamp(square:getLightLevel(self.player:getPlayerNum()), 0, 1) or 1
    local how = Machine.now.glass
    local now, step = getTimestampMs(), 0
    self.isLit = Machine.isOn() and how ~= "bright" and light < (self.isLit and LAMPS_OFF or LAMPS_ON)
    if self.litAt then step = (now - self.litAt) / LAMPS_MS end
    self.litAt = now
    self.night = H.clamp((self.night or 0) + (self.isLit and step or -step), 0, 1)
    self.tint = how == "bright" and 1 or H.clamp(DARKEST + light * LIGHT_GAIN, DARKEST, 1) * (1 - LAMPS_DIM * self.night)
end

function Device:viewModel()
    local now = getTimestampMs()
    if not self.model or now - self.modelAt > MODEL_MS then self.model, self.modelAt = Pages.model(self, self.page, self.tab), now end
    return self.model
end

function Device:isBooting()
    return self.bootAt ~= nil and getTimestampMs() - self.bootAt < BOOT_MS
end

function Device:drawBoot(w, h)
    local share = (getTimestampMs() - self.bootAt) / BOOT_MS
    Glass.text(self, "head", 62, H.text("BootName"), w / 2, h * 0.34, C.high, "middle")
    Glass.text(self, "body", 25, H.text("BootLine"), w / 2, h * 0.48, C.sub, "middle")
    Glass.bar(self, w * 0.3, h * 0.58, w * 0.4, 12, share, C.high)
end

function Device:drawPage(w, h)
    local page, model = Pages[self.page], self:viewModel()
    Glass.drawBack(self, w, h)
    Glass.drawTitle(self, page, H.text("Page_" .. self.page), model.note, w)
    if model.rows then Glass.drawRows(self, model.rows, h) end
    local actions = Glass.drawActions(self, model.actions or {}, w, h)
    Glass.drawSoft(self, Pages.labels(self.page), function(i) return Pages.isOn(self, i) end, function(i) return Pages.isLater(self, i) end, function(i) return Pages.isSwitch(self, i) end, w, h)
    if model.draw then model.draw(self, Glass.middle(w, h)) end
    if not (model.drawSide and model.drawSide(self, Glass.side(w, h, actions))) then Glass.drawSide(self, model.sideTitle, model.side or {}, w, h, actions) end
end

function Device:prerender()
    Draw.Hits.clear(self)
    Rack.place(self, self.width, self.height)
    self.isPlaced, self.isAsking = {}, false
    self:readLight()
    Rack.drawBody(self, self.tint)
    local w, h = Glass.on(self, "main")
    Glass.rect(self, 0, 0, w, h, C.shade)
    if Machine.isOn() then
        if self:isBooting() then
            self:drawBoot(w, h)
        elseif not State.ready then
            Glass.text(self, "head", 30, H.text("Connecting"):upper(), w / 2, h / 2 - 20, C.high, "middle")
        else
            self:drawPage(w, h)
        end
    end
    self:showControls()
    Bays.drawScreens(self, self.player)
end

function Device:render()
    if self.isPlaced[self.map] then
        Glass.on(self, "main")
        H.MapPage.drawOver(self)
    end
    Rack.drawShine(self, "main", self.tint)
    Rack.drawGlow(self, self.night)
    Bays.drawParts(self, self.player, self.tint)
    Rack.drawKeys(self, self.tint)
    self:drawTip()
end

local TIPS = { knob = "TipKnob", mic = "TipMic", card = "TipCard", ["lamp-msg"] = "TipMsg", ["lamp-low"] = "TipLow", ["lamp-link"] = "TipLink", handle = "TipHandle",
    print = "TipPrint", pay = "TipPay", wider = "TipWider", closer = "TipCloser" }

function Device:drawTip()
    local x, y = self:getMouseX(), self:getMouseY()
    local name = self:isMouseOver() and Rack.hitAt(self, x, y)
    if not name or not TIPS[name] then return end
    local text = H.text(TIPS[name])
    local w, h = Look.textWidth(text) + 20, Look.fontHeight() + 10
    x, y = H.clamp(x - w / 2, 0, self.width - w), y + 26
    if y + h > self.height then y = self:getMouseY() - h - 10 end
    Draw.rect(self, x, y, w, h, C.back, 0.94)
    Draw.frame(self, x, y, w, h, C.high)
    Draw.text(self, text, x + 10, y + 5, C.ink)
end

function Device:setPower(isOn)
    if Machine.isOn() ~= isOn then Machine.toggle() end
    if isOn then self.bootAt = getTimestampMs() end
end

function Device:turnKnob(stop)
    local wasOn = Machine.isOn()
    Machine.set("stop", H.clamp(stop, 0, Rack.KNOB_STOPS - 1))
    if not wasOn and Machine.isOn() then self.bootAt = getTimestampMs() end
end

local function openLamp(page, tab)
    return function(self) self:showPage(page, tab) end
end

local PARTS = {
    back = Device.goBack,
    ok = function(self)
        local main = self:viewModel().actions
        if main and main[1] and main[1].run then main[1].run() end
    end,
    wider = function() Bays.zoom(-1) end,
    closer = function() Bays.zoom(1) end,
    pay = function() Bays.say(H.text("SlipNoBasket")) end,
    print = function() Bays.say(H.text("SlipNoPaper")) end,
    mic = function()
        Machine.set("mic", not Machine.now.mic)
        Bays.say(H.text(Machine.now.mic and "SlipMic" or "SlipMicOff"))
    end,
    card = openLamp("bank"), ["lamp-msg"] = openLamp("radio", "mail"), ["lamp-low"] = openLamp("rig"), ["lamp-link"] = openLamp("home", "crew"),
}
for _, station in ipairs(Bays.STATIONS) do
    PARTS[station.id] = function(self)
        Bays.tune(station.id)
        if self.page == "radio" then self:showTab(Pages.TAB_OF_STATION[station.id]) end
    end
end

function Device:pushPart(name, x, y)
    Rack.press(self, name)
    self.holding = name
    if name == "knob" then
        self.turning = true
        self:turnKnob(Rack.knobStopAt(self, x, y))
        Machine.play("knob")
        return
    end
    if name == "handle" then
        if self.onClose then self.onClose() end
        return
    end
    Machine.play(name == "mic" and "switch" or "key")
    if not Machine.isOn() then return end
    local soft = name:match("^soft(%d)$")
    if soft then
        Pages.pushSoft(self, tonumber(soft))
    elseif Pages[name] and Pages.isKey(name) then
        self:showPage(name)
    elseif PARTS[name] then
        PARTS[name](self)
    end
    self:stale()
end

function Device:press(x, y)
    local hit = Draw.Hits.at(self, x, y)
    if hit then
        Machine.play("tap")
        hit.action()
        self:stale()
        return true
    end
    local name = Rack.hitAt(self, x, y)
    if name then self:pushPart(name, x, y) end
    return name ~= nil
end

function Device:release()
    self.holding, self.turning = nil, nil
end

function Device:turnWithMouse()
    if not self.turning then return false end
    local stop = Rack.knobStopAt(self, self:getMouseX(), self:getMouseY())
    if math.abs(stop - Machine.now.stop) < Rack.KNOB_STOPS / 2 then self:turnKnob(stop) end
    return true
end

function Device:onMouseDown(x, y)
    self:press(x, y)
    return true
end

function Device:onMouseMove() return self:turnWithMouse() end
function Device:onMouseMoveOutside() return self:turnWithMouse() end

function Device:onMouseUp()
    self:release()
    return true
end

function Device:onMouseUpOutside()
    self:release()
    return true
end

function Device:onMouseWheel(del)
    local x, y = self:getMouseX(), self:getMouseY()
    if Rack.hitAt(self, x, y) == "knob" then
        self:turnKnob(Machine.now.stop - del)
        Machine.play("knob")
        return true
    end
    if not Machine.isOn() then return true end
    Glass.on(self, "main")
    local left, top, w, h = Glass.real(self, 0, 0, Glass.LIST_W, Glass.HIGH)
    if x >= left and x < left + w and y >= top and y < top + h then
        self.rowFrom = (self.rowFrom or 1) + del
    else
        Pages.wheel(self, del)
    end
    self:stale()
    return true
end

function Device:onShow(args)
    Rack.place(self, self.width, self.height)
    self:addControls()
    if Machine.isOn() and not self.wasShown then self.bootAt = getTimestampMs() end
    self.wasShown = true
    self:showPage(args and args.page or self.page)
    self.isQuiet = true
end

function Device:onHide()
    self:release()
    leaveField(self)
    if self.map then self.map:letGo() end
    if not self.loggedPage then return end
    H.log("PDA closed: " .. self.loggedPage)
    self.loggedPage = nil
end
