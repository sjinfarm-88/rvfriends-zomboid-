require "ISUI/ISUI3DModel"
require "RVFHandheld/Look"

local H = RVFHandheld
if H.Portrait then return end

local ZOOM, DOWN = 11, -0.85

local Portrait = ISUI3DModel:derive("RVFHandheldPortrait")
H.Portrait = Portrait

function Portrait.new(player)
    local o = ISUI3DModel.new(Portrait, 0, 0, 100, 100)
    o.player = player
    o:initialise()
    o:instantiate()
    o:setState("idle")
    o:setDirection(IsoDirections.S)
    o:setIsometric(false)
    o:setZoom(ZOOM)
    o:setYOffset(DOWN)
    o:setCharacter(player)
    return o
end

function Portrait:onMouseDown() return false end
function Portrait:onMouseUp() return false end
function Portrait:onMouseWheel() return false end
