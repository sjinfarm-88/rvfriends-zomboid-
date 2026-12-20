require "RVFCreator/Core"

local C = RVFCreator
local Bd = {}
C.Body = Bd

Bd.BUILDS = { "Slim", "Average", "Athletic", "Heavy", "ElfSlender" }
Bd.GAME = "game"

local function desc()
    return MainScreen.instance.desc
end

function Bd.available()
    return type(RVFBodyModel_model) == "function"
end

local function sex()
    return desc():isFemale() and "F" or "M"
end

function Bd.exists(build)
    local sm = getScriptManager()
    return sm.getModelScript ~= nil and sm:getModelScript("RVFBodyModel_" .. sex() .. "_" .. build) ~= nil
end

function Bd.builds()
    local out = { { id = Bd.GAME, build = Bd.GAME, ready = true } }
    if not Bd.available() then return out end
    for _, build in ipairs(Bd.BUILDS) do
        table.insert(out, { id = sex() .. "_" .. build, build = build, ready = Bd.exists(build) })
    end
    return out
end

function Bd.reset()
    Bd.choice = Bd.available() and "Average" or Bd.GAME
    Bd.pending = nil
end

function Bd.id()
    if not Bd.choice or Bd.choice == Bd.GAME then return nil end
    return sex() .. "_" .. Bd.choice
end

function Bd.apply()
    local hv = desc():getHumanVisual()
    local id = Bd.id()
    if not id or not Bd.available() or not Bd.exists(Bd.choice) then
        hv:setForceModel(nil)
        Bd.pending = nil
        return true
    end
    local model = RVFBodyModel_model(id)
    if not model then
        Bd.pending = id
        return false
    end
    hv:setForceModel(model)
    Bd.pending = nil
    return true
end

function Bd.set(build)
    Bd.choice = build
    return Bd.apply()
end

function Bd.retry()
    if Bd.pending and Bd.pending == Bd.id() then return Bd.apply() end
    return false
end

function Bd.clear()
    local d = MainScreen.instance and MainScreen.instance.desc
    if d then d:getHumanVisual():setForceModel(nil) end
end

function Bd.look()
    local id = Bd.id()
    if not id or not Bd.available() then return nil end
    return { body = id }
end

Bd.reset()

return Bd
