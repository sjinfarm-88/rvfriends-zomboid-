require "RVFCreator/Core"

local C = RVFCreator
local L = {}
C.Looks = L

local function main()
    return (C.Model.screens())
end

local function panel()
    local m = main()
    return m and m.characterCustomisationPanel
end

function L.available()
    local p = panel()
    return p ~= nil and p.faceMenu ~= nil and main().spn_update_character_customisation ~= nil
end

L.PHOTO = { "^Base%.SlopFace", "^Base%.AddSlopFace" }

function L.isPhoto(itemId)
    for _, pattern in ipairs(L.PHOTO) do
        if string.find(itemId or "", pattern) then return true end
    end
    return false
end

local textures = {}

function L.label(text, fallback)
    text = text or fallback or ""
    if text:find("^IGUI_") then
        text = text:gsub("^IGUI_Face_", ""):gsub("^IGUI_BodyDetail_", ""):gsub("^IGUI_", ""):gsub("_", " ")
    end
    return text
end

function L.texture(o)
    if not o.id or o.id == "" then return nil end
    local key = o.id .. "#" .. tostring(o.texture or 0)
    if textures[key] == nil then
        textures[key] = false
        local ok, tex = pcall(function()
            local ci = ScriptManager.instance:getItem(o.id):getClothingItemAsset()
            local list = ci:getBaseTextures()
            if list:isEmpty() then list = ci:getTextureChoices() end
            local index = math.min(math.max(o.texture or 0, 0), list:size() - 1)
            return getTexture("media/textures/" .. list:get(index) .. ".png")
        end)
        if ok and tex then textures[key] = tex end
    end
    return textures[key] or nil
end

local function sorted(options, selected)
    local out = {}
    local showLocked = isDebugEnabled and isDebugEnabled()
    for name, v in pairs(options or {}) do
        if showLocked or not v.locked then
            table.insert(out, { name = name, label = L.label(v.display, name), sort = v.sort or "b", icon = v.icon,
                picked = selected[name] == true, vision = v.visionModifier == true,
                id = v.id, texture = v.texture, photo = L.isPhoto(v.id) })
        end
    end
    table.sort(out, function(a, b)
        if a.sort ~= b.sort then return a.sort < b.sort end
        return a.label < b.label
    end)
    return out
end

function L.faces()
    if not L.available() then return {} end
    local menu = panel().faceMenu
    return sorted(menu.options, menu.selectedOptions or {})
end

function L.details()
    if not L.available() or not panel().bodyDetailMenu then return {} end
    local menu = panel().bodyDetailMenu
    return sorted(menu.options, menu.selectedOptions or {})
end

local DEFAULT_FACE, FACE_SLOT = "SPNCC.DefaultFace", "SPNCC:Face"
local PAINT_SLOTS = { "^spncc:", "^rvfcreator:" }

function L.isPaintSlot(loc)
    local key = tostring(loc):lower()
    for _, pattern in ipairs(PAINT_SLOTS) do
        if key:find(pattern) then return true end
    end
    return false
end

local function defaultFaceWorn()
    local desc = MainScreen.instance.desc
    local slot = ItemBodyLocation.get(ResourceLocation.of(FACE_SLOT))
    local item = slot and desc:getWornItem(slot)
    return item and item:getFullType() == DEFAULT_FACE and item or nil
end

function L.takeOffDefaultFace()
    local item = defaultFaceWorn()
    if not item then return end
    MainScreen.instance.desc:getWornItems():remove(item)
    L.defaultFaceOff = true
end

local function apply()
    main():spn_update_character_customisation()
    if C.Body and C.Body.showsOurBody() then L.takeOffDefaultFace() end
end

function L.wearDefaultFace()
    if not L.defaultFaceOff or not L.available() then return end
    L.defaultFaceOff = nil
    apply()
end

function L.setFace(name)
    panel():setSelectedFace(name)
    apply()
end

function L.setDetail(name, on)
    local menu = panel().bodyDetailMenu
    if (menu.selectedOptions and menu.selectedOptions[name] == true) ~= on then
        if on then menu:setSelectedOption(name) else menu:removeSelectedOption(name) end
    end
    apply()
end

function L.face()
    if not L.available() then return nil end
    local face = panel().faceMenu:getSelectedOption()
    return face and face.name or nil
end

function L.state()
    if not L.available() then return nil end
    local face = panel().faceMenu:getSelectedOption()
    local details = {}
    for name in pairs(panel().bodyDetailMenu and panel().bodyDetailMenu.selectedOptions or {}) do table.insert(details, name) end
    table.sort(details)
    return { face = face and face.name or nil, details = details }
end

function L.restore(state)
    if not state or not L.available() then return end
    local p = panel()
    if state.face and p.faceMenu.options[state.face] then p:setSelectedFace(state.face) end
    if p.bodyDetailMenu then
        local names = {}
        for _, n in ipairs(state.details or {}) do
            if p.bodyDetailMenu.options[n] then table.insert(names, n) end
        end
        p:setSelectedBodyDetails(names)
    end
    apply()
end

return L
