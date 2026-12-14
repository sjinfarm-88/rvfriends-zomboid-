-- Item scripts in four mods name create and eat functions that nothing loaded defines on 42.22.

-- Authentic Z and Special Emergency Vehicles: the game's former names for these.
if ItemCodeOnCreate then
  SpecialLootSpawns = SpecialLootSpawns or {}
  SpecialLootSpawns.OnCreateGasMask = SpecialLootSpawns.OnCreateGasMask or ItemCodeOnCreate.onCreateGasMask
  SpecialLootSpawns.OnCreateSCBA = SpecialLootSpawns.OnCreateSCBA or ItemCodeOnCreate.onCreateGasMask
  SpecialLootSpawns.OnCreateSodaCan = SpecialLootSpawns.OnCreateSodaCan or ItemCodeOnCreate.onCreateSodaCan
end

-- Butchering Animals Plus caustic soda: the game's former name for eating rat poison.
if RecipeCodeOnEat then
  OnEat_RatPoison = OnEat_RatPoison or RecipeCodeOnEat.consumeRatPoison
end

-- Authentic Z's chainsaw and the Police Pack's Maglite: their authors took the code out and left the name.
local function retiredByItsAuthor() end

AZ_ChainsawUtil = AZ_ChainsawUtil or {}
AZ_ChainsawUtil.OnCreate = AZ_ChainsawUtil.OnCreate or {}
AZ_ChainsawUtil.OnCreate.TurnOffChainsaw = AZ_ChainsawUtil.OnCreate.TurnOffChainsaw or retiredByItsAuthor
Hardwood_OnCreateMaglight = Hardwood_OnCreateMaglight or retiredByItsAuthor

print("[RVFriendsFixes] item callbacks ready")
