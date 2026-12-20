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
end

function Fc.using()
    return Fc.look ~= nil and Fc.look.face > 0
end

function Fc.defaultLook()
    local hair = desc():getHumanVisual():getHairColor()
    local brow = hair and { r = hair:getRedFloat() * 0.85, g = hair:getGreenFloat() * 0.85, b = hair:getBlueFloat() * 0.85 } or { r = 0.25, g = 0.18, b = 0.12 }
    local eye = FK.EYE_COLOURS[2]
    return { face = 1, brows = 1, eyeL = { r = eye.r, g = eye.g, b = eye.b }, eyeR = { r = eye.r, g = eye.g, b = eye.b }, browColour = brow }
end

function Fc.get(field)
    if not Fc.look then return field == "face" and 0 or nil end
    return Fc.look[field]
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
    Fc.look = nil
    Fc.apply()
end

function Fc.clearSpongieFace()
    if not L.available() then return end
    local menu = MainScreen.instance.charCreationMain.characterCustomisationPanel.faceMenu
    for _, name in ipairs({ "DefaultFace", "Default" }) do
        if menu.options and menu.options[name] then
            L.setFace(name)
            return
        end
    end
end

function Fc.apply()
    if not Fc.using() and not Fc.shown then return end
    local ok, err = pcall(FK.dressDesc, desc(), Fc.using() and Fc.look or nil)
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
    if not look or look.face == 0 then return "" end
    return table.concat({ look.face, look.brows, hex(look.eyeL), hex(look.eyeR), hex(look.browColour) }, ".")
end

function Fc.decode(text)
    local f, b, l, r, bc = tostring(text or ""):match("^(%d+)%.(%d+)%.([%x-]+)%.([%x-]+)%.([%x-]+)$")
    if not f then return nil end
    return FK.clean({ face = tonumber(f), brows = tonumber(b), eyeL = unhex(l), eyeR = unhex(r), browColour = unhex(bc) })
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
