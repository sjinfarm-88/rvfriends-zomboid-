-- When two mods (or a mod and the game) write the same 3D model, the game keeps the last copy but loses its name,
-- and an item that names the model without its module is left with "<module>.null": no model in the hand or on the ground.
-- Each such item gets the model's full name back, read from the item's own script.

local MODEL_SETTINGS = { "StaticModel", "WorldStaticModel" }

local function trimmed(text)
  return string.match(text, "^%s*(.-)%s*$")
end

local function valuesAsTheGameReadsThem(body)
  local values = {}
  local function readBlock(position, keepValues)
    local start, index = position, position
    while index <= #body do
      local character = string.sub(body, index, index)
      if character == "{" then
        index = readBlock(index + 1, false)
        start = index
      elseif character == "}" then
        return index + 1
      elseif character == "," then
        if keepValues then values[#values + 1] = string.sub(body, start, index - 1) end
        start = index + 1
      end
      index = index + 1
    end
    return index
  end
  local opening = string.find(body, "{", 1, true)
  if opening then readBlock(opening + 1, true) end
  return values
end

local function writtenModel(item, setting)
  local wanted = string.lower(setting)
  local written
  local modAndBodyPairs = item:getLoadedScriptBodies()
  for index = 1, modAndBodyPairs:size() - 1, 2 do
    for _, value in ipairs(valuesAsTheGameReadsThem(modAndBodyPairs:get(index))) do
      local key, rest = string.match(value, "^([^=]*)=([^=]*)")
      if key and string.lower(trimmed(key)) == wanted then written = trimmed(rest) end
    end
  end
  return written
end

local function fullModelName(item, written)
  local scripts = getScriptManager()
  local model = scripts:getModelScript(item:getModuleName() .. "." .. written) or scripts:getModelScript("Base." .. written)
  return model and model:getScriptObjectFullType()
end

local function currentModel(item, setting)
  if setting == "StaticModel" then return item:getStaticModel() end
  return item:getWorldStaticModel()
end

local restored, notRestored = 0, {}
local items = getScriptManager():getAllItems()
for index = 0, items:size() - 1 do
  local item = items:get(index)
  for _, setting in ipairs(MODEL_SETTINGS) do
    local current = currentModel(item, setting)
    if current and string.sub(current, -5) == ".null" then
      local written = writtenModel(item, setting)
      local fullName = written and not string.find(written, ".", 1, true) and fullModelName(item, written)
      if fullName then
        item:DoParam(setting .. " = " .. fullName)
        restored = restored + 1
      else
        notRestored[#notRestored + 1] = tostring(item:getFullName()) .. " " .. setting
      end
    end
  end
end
print("[RVFriendsFixes] item model names restored: " .. restored
  .. (#notRestored > 0 and ("; not restored: " .. table.concat(notRestored, ", ")) or ""))
