require "RVFCreator/Core"

local C = RVFCreator
local Bd = {}
C.Body = Bd

Bd.BUILDS = { "Slim", "Average", "Athletic", "Heavy", "ElfSlender" }
Bd.GAME = "game"
Bd.ELF_BUILD = "ElfSlender"
Bd.ELVES = { highelf = true, woodelf = true, darkelf = true }
Bd.PIECES = { "RVFBodyModel.Body", "RVFBodyModel.Head_", "RVFBodyModel.Ears_" }
Bd.EARS = { highelf = "HighElf", woodelf = "WoodElf", darkelf = "DarkElf", halfelf = "HalfElf" }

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

local function heritageId()
    local h = C.Model and C.Model.heritage()
    return h and h.id or "human"
end

function Bd.reset()
    Bd.choice = Bd.available() and "Average" or Bd.GAME
    Bd.auto = Bd.available()
    Bd.head = nil
    Bd.pending = nil
end

function Bd.current()
    if Bd.auto then
        if Bd.ELVES[heritageId()] and Bd.exists(Bd.ELF_BUILD) then return Bd.ELF_BUILD end
        return "Average"
    end
    return Bd.choice
end

function Bd.id()
    local build = Bd.current()
    if not build or build == Bd.GAME then return nil end
    return sex() .. "_" .. build
end

function Bd.showsOurBody()
    return Bd.available() and Bd.id() ~= nil and Bd.exists(Bd.current())
end

function Bd.heads()
    local model = RVFBodyModel
    if not model or not model.heads or not Bd.id() then return {} end
    local ok, list = pcall(model.heads, sex(), heritageId(), Bd.id())
    if ok and list then return list end
    C.log("heads failed: " .. tostring(list))
    return {}
end

function Bd.paintedFace()
    if C.Face and C.Face.usingFace() then return true end
    local photo = C.Looks and C.Looks.face()
    return photo ~= nil and not photo:find("Default", 1, true)
end

function Bd.shownHead()
    local usual
    for _, head in ipairs(Bd.heads()) do
        if head.id == Bd.head then return head end
        if head.default then usual = usual or head end
    end
    if Bd.paintedFace() then return nil end
    return usual
end

function Bd.paintsDetails(id)
    if not id then
        local head = Bd.shownHead()
        id = head and head.id
    end
    return id ~= nil and type(RVFBodyModel_paintsDetails) == "function" and RVFBodyModel_paintsDetails(id) == true
end

function Bd.setHead(id)
    Bd.head = id
    return Bd.apply()
end

function Bd.pickHead(id)
    if C.Face.using() then C.Face.takeOff(Bd.paintsDetails(id)) end
    if Bd.paintedFace() then C.Face.clearSpongieFace() end
    return Bd.setHead(id)
end

function Bd.paintFace(tryingOn)
    local head, kit = Bd.head, C.Face.look
    local face = kit and kit.face
    Bd.head = nil
    if not Bd.paintedFace() then
        local kept = C.Face.kept
        C.Face.look = kit or kept
        C.Face.set("face", math.max(1, kept and kept.face or C.Face.get("face")), tryingOn)
    end
    Bd.apply()
    return function()
        if kit then kit.face = face end
        C.Face.look = kit
        C.Face.apply()
        Bd.setHead(head)
    end
end

-- HumanVisual.copyFrom hands these objects on to every 3D picture, and the game paints from them a frame later,
-- so a picture only keeps its own skin tone and head when the next one is dressed with new objects.
local function takeOffPieces(hv)
    local visuals = hv:getBodyVisuals()
    for i = visuals:size() - 1, 0, -1 do
        local itemType = visuals:get(i):getItemType()
        for _, piece in ipairs(Bd.PIECES) do
            if itemType:sub(1, #piece) == piece then
                hv:removeBodyVisualFromItemType(itemType)
                break
            end
        end
    end
end

local function wearHead(head, body)
    local model = RVFBodyModel
    if not model or not model.previewHead then return false end
    takeOffPieces(desc():getHumanVisual())
    body = body or Bd.id() or Bd.GAME
    local skin = body ~= Bd.GAME and C.Tones and C.Tones.saved() or nil
    return model.previewHead(desc():getHumanVisual(), { body = body, head = head, skin = skin }, heritageId(), desc():isFemale(), Bd.paintedFace()) == true
end

function Bd.earType()
    local ears = Bd.EARS[heritageId()]
    if not ears or not Bd.showsOurBody() then return nil end
    local fullType = "RVFBodyModel.Ears_" .. sex() .. "_" .. ears .. "_Neutral"
    if not getScriptManager():FindItem(fullType) then return nil end
    return fullType
end

function Bd.applyEars()
    local hv = desc():getHumanVisual()
    local want = not wearHead(Bd.head) and Bd.earType() or nil
    if Bd.shownEars then
        hv:removeBodyVisualFromItemType(Bd.shownEars)
        Bd.shownEars = nil
    end
    if not want then return end
    if RVFBodyModel and RVFBodyModel.wearPiece then
        RVFBodyModel.wearPiece(hv, want, { skin = C.Tones and C.Tones.saved() }, heritageId())
    else
        local visual = hv:addBodyVisualFromItemType(want)
        if visual then visual:setTextureChoice(hv:getSkinTextureIndex()) end
    end
    Bd.shownEars = want
end

function Bd.apply()
    local okEars, err = pcall(Bd.applyEars)
    if not okEars then C.log("ear preview failed: " .. tostring(err)) end
    if Bd.facedFor ~= Bd.showsOurBody() then
        Bd.facedFor = Bd.showsOurBody()
        if C.Face then C.Face.apply() end
        if C.Looks and not Bd.showsOurBody() then C.Looks.wearDefaultFace() end
    end
    if C.Looks and Bd.showsOurBody() then C.Looks.takeOffDefaultFace() end
    local hv = desc():getHumanVisual()
    local id = Bd.id()
    if not Bd.showsOurBody() then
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
    Bd.auto = false
    return Bd.apply()
end

function Bd.setAuto()
    Bd.auto = Bd.available()
    return Bd.apply()
end

function Bd.saved()
    if Bd.auto then return "auto" end
    return Bd.choice or ""
end

function Bd.retry()
    if Bd.pending and Bd.pending == Bd.id() then return Bd.apply() end
    return false
end

function Bd.clear()
    local d = MainScreen.instance and MainScreen.instance.desc
    if not d then return end
    local hv = d:getHumanVisual()
    hv:setForceModel(nil)
    pcall(wearHead, nil, Bd.GAME)
    if Bd.shownEars then
        hv:removeBodyVisualFromItemType(Bd.shownEars)
        Bd.shownEars = nil
    end
end

function Bd.look()
    local id = Bd.id()
    if not id or not Bd.available() then return nil end
    return { body = id, head = Bd.head }
end

Bd.reset()

return Bd
