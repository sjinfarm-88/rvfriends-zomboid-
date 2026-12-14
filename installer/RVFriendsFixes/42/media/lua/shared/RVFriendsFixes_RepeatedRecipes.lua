-- Several KI5 mods each write out the same recipe in full, and the game adds every copy's inputs, outputs and tags together.
-- Each recipe named here goes back to one copy: the last one the game read.

local writtenOutByMoreThanOneMod = {
  "80sPickupMakeTire",
  "ISOMakeContainerDoor",
}

local function everyCopyIsWhole(modAndBodyPairs)
  for index = 1, modAndBodyPairs:size() - 1, 2 do
    local body = modAndBodyPairs:get(index)
    if not (string.find(body, "inputs%s*{") and string.find(body, "outputs%s*{")) then return false end
  end
  return true
end

local function keepLastCopy(recipe)
  local modAndBodyPairs = recipe:getLoadedScriptBodies()
  local copies = modAndBodyPairs:size() / 2
  if copies < 2 or not everyCopyIsWhole(modAndBodyPairs) then return end

  recipe:getInputs():clear()
  recipe:getOutputs():clear()
  recipe:getIoLines():clear()
  recipe:getModTags():clear()
  recipe:Load(recipe:getName(), modAndBodyPairs:get(modAndBodyPairs:size() - 1))
  print("[RVFriendsFixes] recipe " .. recipe:getName() .. ": " .. copies .. " copies read as one")
end

for _, name in ipairs(writtenOutByMoreThanOneMod) do
  local recipe = getScriptManager():getCraftRecipe(name)
  if recipe then keepLastCopy(recipe) end
end
