RVFBodyModel = RVFBodyModel or {}
local M = RVFBodyModel

M.HEAD_ITEM = "RVFBodyModel.Head_"
M.EAR_ITEM = "RVFBodyModel.Ears_"
M.BODIES_FOR_HEADS = { F_ElfSlender = true, F_Slim = true, F_Average = true, F_Athletic = true, F_Heavy = true,
    M_ElfSlender = true, M_Slim = true, M_Average = true, M_Athletic = true, M_Heavy = true }
M.POINTED_EARS = { highelf = true, woodelf = true, darkelf = true, halfelf = true }
M.ELVEN_TONES = { "HighElfMoon", "HighElfRose", "HighElfGold", "WoodElfFawn", "WoodElfOlive", "WoodElfCopper", "WoodElfBark",
    "DarkElfMoonpale", "DarkElfAsh", "DarkElfSlate", "DarkElfObsidian" }

-- Red, green and blue at the neck of every elven tone that is painted. A tone that is missing here is drawn as the game's nearest skin.
M.TONE_COLOURS = {
    HighElfMoon = { 248, 213, 198 },
    HighElfRose = { 244, 198, 182 },
    HighElfGold = { 238, 194, 146 },
    WoodElfFawn = { 222, 172, 132 },
    WoodElfOlive = { 190, 143, 103 },
    WoodElfCopper = { 172, 120, 90 },
    WoodElfBark = { 124, 84, 61 },
    DarkElfMoonpale = { 206, 196, 206 },
    DarkElfAsh = { 158, 149, 162 },
    DarkElfSlate = { 110, 106, 122 },
    DarkElfObsidian = { 68, 60, 74 },
}

-- "default" lists the peoples who get this head when nothing was picked; without a match the first head with their kind of ears.
M.HEADS = {
    { id = "F_HighElf", sex = "F", pointed = true, default = { highelf = true, darkelf = true } },
    { id = "F_WoodElf", sex = "F", pointed = true, default = { woodelf = true, halfelf = true } },
    { id = "F_Ruth", sex = "F" },
    { id = "F_Mara", sex = "F" },
    { id = "F_Joon", sex = "F" },
    { id = "M_HighElf", sex = "M", pointed = true, default = { highelf = true, woodelf = true, halfelf = true } },
    { id = "M_DarkElf", sex = "M", pointed = true, default = { darkelf = true } },
    { id = "M_Cole", sex = "M" },
    { id = "M_Dante", sex = "M" },
    { id = "M_Vic", sex = "M" },
}

M.WOMENS_HAIR_OVER_EARS = { Braids = true, Grungey = true, Grungey02 = true, OverEye = true, OverEyeCurly = true, OverLeftEye = true }

function M.hairOverEars(human, female)
    return female and M.WOMENS_HAIR_OVER_EARS[human:getHairModel() or ""] == true
end

-- The elven tone from the creator and its place among an elven head's pictures, which start with the game's five skins.
function M.elvenTone(look, heritage)
    if not look or not M.POINTED_EARS[heritage] then return nil end
    for i, id in ipairs(M.ELVEN_TONES) do
        if id == look.skin and M.TONE_COLOURS[id] then return id, 4 + i end
    end
    return nil
end

function M.toneColour(id)
    local colour = M.TONE_COLOURS[id]
    if not colour then return nil end
    return colour[1], colour[2], colour[3]
end

local function choices(sex, heritage)
    local pointed = M.POINTED_EARS[heritage] == true
    local out, usual = {}, 1
    for _, head in ipairs(M.HEADS) do
        if head.sex == sex and (head.pointed == true) == pointed then
            out[#out + 1] = head
            if head.default and head.default[heritage] then usual = #out end
        end
    end
    return out, usual
end

-- painted: the player chose a drawn or photo face, which only shows on the body's own head. A head they picked themselves still wins.
function M.headFor(look, heritage, female, painted)
    local body = M.bodyNameFor(look, heritage, female)
    if not body or not M.BODIES_FOR_HEADS[body] then return nil end
    local fitting, usual = choices(female and "F" or "M", heritage)
    for _, head in ipairs(fitting) do
        if look and head.id == look.head then return head.id end
    end
    if painted then return nil end
    return fitting[usual] and fitting[usual].id or nil
end

function M.headItemFor(look, heritage, female, tucked, painted)
    local id = M.headFor(look, heritage, female, painted)
    return id and M.HEAD_ITEM .. id .. (tucked and "_Tucked" or "") or nil
end

function M.heads(sex, heritage, body)
    local out = {}
    local name = body or sex .. "_" .. (M.isElven(heritage) and "ElfSlender" or "Average")
    if not M.BODIES_FOR_HEADS[name] then return out end
    local fitting, usual = choices(sex, heritage)
    for i, head in ipairs(fitting) do
        out[i] = { id = head.id, name = getText("UI_RVFBodyModel_Head_" .. head.id), default = i == usual }
    end
    return out
end

local function isPiece(itemType)
    return type(itemType) == "string" and (itemType:sub(1, #M.EAR_ITEM) == M.EAR_ITEM or itemType:sub(1, #M.HEAD_ITEM) == M.HEAD_ITEM)
end

-- Puts one head or pair of ears on in the player's skin tone and takes any other off; nil takes all off. True when something changed.
function M.wearPiece(human, target, look, heritage)
    local tone = math.max(0, math.min(4, human:getSkinTextureIndex()))
    local _, elven = M.elvenTone(look, heritage)
    tone = elven or tone
    local changed, worn = false, false
    local visuals = human:getBodyVisuals()
    for i = visuals:size() - 1, 0, -1 do
        local visual = visuals:get(i)
        local itemType = visual:getItemType()
        if itemType == target then
            worn = true
            if visual:getTextureChoice() ~= tone then
                visual:setTextureChoice(tone)
                changed = true
            end
        elseif isPiece(itemType) then
            human:removeBodyVisualFromItemType(itemType)
            changed = true
        end
    end
    if target and not worn then
        local visual = human:addBodyVisualFromItemType(target)
        if visual then
            visual:setTextureChoice(tone)
            changed = true
        end
    end
    return changed
end

function M.previewHead(human, look, heritage, female, painted)
    local item = M.headItemFor(look, heritage, female, M.hairOverEars(human, female), painted)
    M.wearPiece(human, item, look, heritage)
    M.markBody(human, M.markFor({ look = look, heritage = heritage }, female))
    return item ~= nil
end
