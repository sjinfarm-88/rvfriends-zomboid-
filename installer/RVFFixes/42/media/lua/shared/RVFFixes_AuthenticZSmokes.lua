-- Authentic Z's cigars and cigarette holder run eat code written for stats the game no longer has.
-- The game's own smoking code takes over, with the sickness Authentic Z gave non-smokers.

local smokes = {
  "AuthenticZClothing.CigarAZ2",
  "AuthenticZClothing.CigarAZHalf",
  "AuthenticZClothing.AuthenticCigaretteHolder_Cig",
}

for _, fullType in ipairs(smokes) do
  local item = getScriptManager():getItem(fullType)
  if item then
    item:DoParam("OnEat = RecipeCodeOnEat.consumeNicotine")
    item:DoParam("FoodSicknessChange = 14")
  end
end
