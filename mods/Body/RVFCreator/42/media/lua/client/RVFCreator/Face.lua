require "RVFCreator/Core"
require "RVFCreator/FaceKit"
require "RVFCreator/Looks"

local C = RVFCreator
local FK = C.FaceKit
local L = C.Looks
local Fc = {}
C.Face = Fc

local function desc()
    return MainScreen.instance.desc
end

function Fc.reset()
    Fc.look = nil
    Fc.kept = nil
end

function Fc.using()
    return not FK.isEmpty(Fc.look)
end

function Fc.usingFace()
    return Fc.look ~= nil and Fc.look.face > 0
end

function Fc.defaultLook()
    local hair = desc():getHumanVisual():getHairColor()
    local brow = hair and { r = hair:getRedFloat() * 0.85, g = hair:getGreenFloat() * 0.85, b = hair:getBlueFloat() * 0.85 } or { r = 0.25, g = 0.18, b = 0.12 }
    local eye = FK.EYE_COLOURS[2]
    return FK.clean({ face = 1, brows = 1, eyeL = { r = eye.r, g = eye.g, b = eye.b }, eyeR = { r = eye.r, g = eye.g, b = eye.b }, browColour = brow })
end

function Fc.get(field)
    if not Fc.look then
        if field == "face" then return 0 end
        for _, d in ipairs(FK.DETAILS) do
            if d.field == field then return 0 end
        end
        return nil
    end
    return Fc.look[field]
end

function Fc.setDetail(field, value, tryingOn)
    if not Fc.look then
        Fc.look = FK.clean({ face = 0 })
    end
    Fc.look[field] = value
    Fc.apply()
end

function Fc.set(field, value, tryingOn)
    Fc.look = Fc.look or Fc.defaultLook()
    Fc.look[field] = value
    if field == "face" and value > 0 and not tryingOn then Fc.clearSpongieFace() end
    Fc.apply()
end

local function folder(female)
    if female == nil then female = desc():isFemale() end
    return female and "F" or "M"
end

function Fc.tone()
    return FK.toneOf(desc():getHumanVisual()) + 1
end

function Fc.faceTexture(face, female, tone)
    return getTexture(string.format("media/textures/RVFFaces/%s/Face%d_%d.png", folder(female), face, tone or Fc.tone()))
end

function Fc.browTexture(brows, female)
    return getTexture(string.format("media/textures/RVFFaces/%s/Brows%d.png", folder(female), brows))
end

function Fc.setEyes(colour, side)
    Fc.look = Fc.look or Fc.defaultLook()
    local copy = colour and { r = colour.r, g = colour.g, b = colour.b } or nil
    if side ~= "R" then Fc.look.eyeL = copy end
    if side ~= "L" then Fc.look.eyeR = copy and { r = copy.r, g = copy.g, b = copy.b } or nil end
    Fc.apply()
end

function Fc.setHeadEyes(colour)
    Fc.look = Fc.look or FK.clean({ face = 0 })
    Fc.look.headEyes = colour and 1 or 0
    Fc.look.headEyesColour = colour and { r = colour.r, g = colour.g, b = colour.b } or nil
    Fc.apply()
end

function Fc.headEyes()
    return Fc.get("headEyes") == 1 and Fc.look.headEyesColour or nil
end

function Fc.randomise()
    local list = FK.EYE_COLOURS
    local eye = list[ZombRand(#list) + 1]
    Fc.look = Fc.look or Fc.defaultLook()
    Fc.look.face = ZombRand(#FK.FACES.M) + 1
    Fc.look.brows = ZombRand(#FK.BROWS) + 1
    Fc.look.eyeL = { r = eye.r, g = eye.g, b = eye.b }
    Fc.look.eyeR = Fc.look.eyeL
    Fc.apply()
end

function Fc.off()
    if Fc.look and FK.hasDetails(Fc.look) then
        Fc.look.face = 0
    else
        Fc.look = nil
    end
    Fc.apply()
end

function Fc.takeOff(keepDetails)
    if Fc.usingFace() then Fc.kept = Fc.look end
    local details = keepDetails and FK.hasDetails(Fc.look) and FK.clean(Fc.look) or nil
    if details then details.face = 0 end
    Fc.look = details
    Fc.apply()
end

function Fc.clearSpongieFace()
    if not L.available() then return end
    local menu = C.Model.screens().characterCustomisationPanel.faceMenu
    for _, name in ipairs({ "DefaultFace", "Default" }) do
        if menu.options and menu.options[name] then
            L.setFace(name)
            return
        end
    end
end

function Fc.apply()
    if not Fc.using() and not Fc.shown then return end
    local ok, err = pcall(FK.dressDesc, desc(), Fc.using() and Fc.look or nil, C.Body ~= nil and C.Body.showsOurBody(), C.Tones and C.Tones.saved())
    if not ok then C.log("face kit preview failed: " .. tostring(err)) end
    Fc.shown = Fc.using()
end

function Fc.clear()
    local d = MainScreen.instance and MainScreen.instance.desc
    if d and Fc.shown then pcall(FK.dressDesc, d, nil) end
    Fc.shown = false
end

local function hex(c)
    if not c then return "-" end
    return string.format("%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end

local function unhex(s)
    local r, g, b = tostring(s or ""):match("^(%x%x)(%x%x)(%x%x)$")
    if not r then return nil end
    return { r = tonumber(r, 16) / 255, g = tonumber(g, 16) / 255, b = tonumber(b, 16) / 255 }
end

function Fc.encode(look)
    if FK.isEmpty(look) then return "" end
    local parts = { look.face, look.brows, hex(look.eyeL), hex(look.eyeR), hex(look.browColour) }
    if FK.hasDetails(look) then
        table.insert(parts, look.freckleSpread or 0)
        for _, d in ipairs(FK.DETAILS) do
            table.insert(parts, look[d.field] or 0)
            table.insert(parts, d.colour and hex(look[d.colour]) or "-")
        end
    end
    return table.concat(parts, ".")
end

function Fc.decode(text)
    local parts = {}
    for p in string.gmatch(tostring(text or ""), "[^%.]+") do table.insert(parts, p) end
    if #parts < 5 or not tonumber(parts[1]) or not tonumber(parts[2]) then return nil end
    local look = { face = tonumber(parts[1]), brows = tonumber(parts[2]), eyeL = unhex(parts[3]), eyeR = unhex(parts[4]), browColour = unhex(parts[5]) }
    if #parts >= 6 then
        look.freckleSpread = tonumber(parts[6])
        for i, d in ipairs(FK.DETAILS) do
            look[d.field] = tonumber(parts[5 + i * 2])
            if d.colour then look[d.colour] = unhex(parts[6 + i * 2]) end
        end
    end
    return FK.clean(look)
end

function Fc.restore(text)
    Fc.look = Fc.decode(text)
    Fc.apply()
end

Fc.reset()

Events.OnServerCommand.Add(function(module, command)
    if module ~= "RVFCreator" or command ~= "faceUpdated" then return end
    local player = getSpecificPlayer(0)
    if not player then return end
    player:resetModel()
    triggerEvent("OnClothingUpdated", player)
end)

return Fc
