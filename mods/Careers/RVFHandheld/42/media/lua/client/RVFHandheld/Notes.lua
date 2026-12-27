require "RVFHandheld/Float"
require "RVFHandheld/State"

local H = RVFHandheld
local Float = H.Float
if H.Notes then return end

local Notes = { list = {} }
H.Notes = Notes

local MOST = 40
Notes.LONGEST = 60

local file

local function fileOf(player)
    local name = H.nameOf(player):gsub("[^A-Za-z0-9 ]", function(letter) return string.format("_%x", letter:byte()) end)
    return "RVFHandheld_notes_" .. name:gsub(" ", "") .. ".txt"
end

function Notes.save()
    local values = {}
    for i, note in ipairs(Notes.list) do values["n" .. i] = (note.isDone and "x" or "o") .. note.text end
    Float.writeValues(file, values)
end

function Notes.load()
    if file then Notes.save() end
    file = fileOf(H.player())
    local values = Float.readValues(file)
    Notes.list = {}
    for i = 1, MOST do
        local line = values["n" .. i]
        if line and #line > 1 then Notes.list[#Notes.list + 1] = { isDone = line:sub(1, 1) == "x", text = line:sub(2) } end
    end
end

function Notes.isFull()
    return #Notes.list >= MOST
end

function Notes.add(text)
    if Notes.isFull() then return end
    Notes.list[#Notes.list + 1] = { text = text:gsub("[\r\n]", " "):sub(1, Notes.LONGEST), isDone = false }
    Float.saveSoon(Notes.save)
end

function Notes.tick(i)
    Notes.list[i].isDone = not Notes.list[i].isDone
    Float.saveSoon(Notes.save)
end

function Notes.dropDone()
    local kept = {}
    for _, note in ipairs(Notes.list) do
        if not note.isDone then kept[#kept + 1] = note end
    end
    Notes.list = kept
    Float.saveSoon(Notes.save)
end

function Notes.open()
    local count = 0
    for _, note in ipairs(Notes.list) do
        if not note.isDone then count = count + 1 end
    end
    return count
end

Events.OnGameStart.Add(Notes.load)
Events.OnCreatePlayer.Add(Notes.load)
