# What RVF Body reads from The Only Cure+

**Stop here if you design or code our own bionic limbs (RVF Limbs).** Those are made without knowing how this mod works inside, so whoever works on them must not read this page, nor `RVFBody/Core.lua` and `tools/lua-tests/body_test.lua`. What RVF Limbs needs from RVF Body is in its own spec.

RVF Body reads The Only Cure+ and never writes to it, and works without it.

- `B.tocLimbs(player)` in `Core.lua` asks its `DataController`, whose data sits in global `ModData`, which limbs are gone and what is worn in their place. It gives nil when the mod is off or its data has not arrived.
- `B.limbLoad(limbs)` adds 3 to the body's load for each prosthesis of tier 5. The tier comes from the mod's own `StaticData.GetProsthesisTier`.
- `B.PROSTHESIS_FACTOR` turns that tier into how much a replaced arm or leg counts in `B.capacities`.
- `mod.info` puts RVF Body below `TheOnlyCurePlus`, so its files are there when ours load.
