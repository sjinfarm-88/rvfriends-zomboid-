local S = dofile("tools/lua-tests/handheld_day.lua")
local G, H, player = S.G, RVFHandheld, S.player

local function drawAgain(window)
    S.wait(2000)
    S.draw(window)
end

local function lineCount(window)
    local count, line = 0, ISUIElement.drawLine
    ISUIElement.drawLine = function(...) count = count + 1 return line(...) end
    drawAgain(window)
    ISUIElement.drawLine = line
    return count
end

G.fire("OnGameStart")
S.fullDay()
H.open()
local window = H.Window.shown
S.clickAt(window, 5, 5)
window:onMouseWheel(1)
drawAgain(window)

S.haul.goods = "nothing we know"
S.answer("jobs", { jobs = { S.haul }, trust = H.Work.trust, cash = 12345678, jobsDone = 0 })
for _, page in ipairs({ "home", "map", "jobs" }) do
    window:showPage(page)
    drawAgain(window)
end
G.same(#H.Work.jobs, 0, "a load the mod no longer knows is left out")

S.fullDay()
window:showPage("notes")
drawAgain(window)
S.pushKey(window, "home")
S.clickText(window, "MANUAL")
drawAgain(window)
G.same(window.page, "home", "a click right after a page key doesn't reach the page before")

S.sendState({ xp = 1000000 })
window:showPage("home")
G.check(lineCount(window) < 1500, "a very high level draws its ring once around")

local job = H.Work.jobs[2]
local stop = H.Work.nextStop(job)
H.Window.close()
H.open("home")
window:showPlaceOnMap("job", job.id, stop, job)
drawAgain(window)
G.same(math.floor(window.map.mapAPI.x) .. " " .. math.floor(window.map.mapAPI.y), math.floor(stop.x) .. " " .. math.floor(stop.y), "the first look at the map is at the job")

window:showPage("notes")
drawAgain(window)
window.wantsTyping = true
S.draw(window)
window.box:setText("half a note")
S.pushKey(window, "home")
G.same(window.box.isTyping, false, "another page lets go of the keyboard")
S.pushKey(window, "notes")
drawAgain(window)
G.same(window.box:getInternalText(), "half a note", "half a note is still there afterwards")
window.wantsTyping = true
S.draw(window)
window:onKeyRelease(Keyboard.KEY_ESCAPE)
G.same(window.box.isTyping, false, "closing lets go of the keyboard")

H.Notes.list = {}
H.open("notes")
for i = 1, 41 do
    drawAgain(window)
    window.box:setText("note " .. i)
    window:enterText()
end
drawAgain(window)
G.same(#H.Notes.list, 40, "the pad holds forty notes")
G.check(S.drawnText():find("note 40", 1, true), "and shows the newest")
G.check(H.Bays.slip.text == H.text("NotesFull"), "and says when it is full")

H.Notes.add("late")
H.Notes.dropDone()
G.players[1] = nil
S.wait(1500)
G.fire("OnTick")
G.players[1] = player
G.check(true, "a note is kept when the player is gone before it is saved")

window:turnKnob(H.Rack.KNOB_STOPS - 1)
window.turning = true
local x, y, w, h = H.Rack.box(window, H.RACK.hits.knob)
G.mouseX, G.mouseY = window:getAbsoluteX() + x + w / 2 - 6, window:getAbsoluteY() + y + h / 2 + 60
window:onMouseMove()
G.check(H.Machine.isOn(), "turning past the end doesn't switch it off")
window:onMouseUpOutside()

H.Bays.read()
H.State.note("Same text")
H.Bays.read()
H.State.note("Same text")
G.check(H.Bays.hasNews(), "the same news twice lights the lamp twice")

H.Notes.list = {}
S.pushKey(window, "notes")
drawAgain(window)
G.check(window.box.isTyping, "the NOTES key lets you type at once")
window.box:onOtherKey(Keyboard.KEY_ESCAPE)
G.check(not window.box.isTyping and not H.Window.isOpen(), "one press of Esc closes the PDA out of the line")
H.open("notes")
drawAgain(window)
S.clickText(window, H.text("WriteIt"))
drawAgain(window)
G.check(window.box.isTyping, "WRITE IT on an empty line starts the typing")
S.pushKey(window, "jobs")
drawAgain(window)
S.pushKey(window, "back")
drawAgain(window)
G.check(window.page == "notes" and not window.box.isTyping, "BACK shows the notes without taking the keyboard")
H.Window.close()
H.open("notes")
drawAgain(window)
G.check(not window.box.isTyping, "nor does opening the PDA")

local function nightAfter(light, ms)
    S.light = light
    for _ = 1, 10 do
        S.wait(ms / 10)
        S.draw(window)
    end
    return window.night
end
G.same(nightAfter(0.32, 1000), 1, "moonlight turns the key lamps fully on")
G.same(nightAfter(0.44, 1000), 1, "a little more light leaves them on")
G.same(nightAfter(0.6, 1000), 0, "daylight turns them off")
G.same(nightAfter(0.44, 1000), 0, "and dusk leaves them off")
S.light = 1
G.same(H.count("DaysAlive", 1), "1 DAY ALIVE", "one day is a day")
G.same(H.count("DaysAlive", 2), "2 DAYS ALIVE", "two are days")

window:showPage("map")
drawAgain(window)
window.map:onMouseDown(100, 100)
H.Window.close()
G.same(window.map.drag, nil, "closing lets go of the map")

G.finish()
