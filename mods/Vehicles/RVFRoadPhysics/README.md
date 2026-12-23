# RVF Road Physics

Real driving and real crashes. Needs ZombieBuddy; without its Java file cars drive and crash as in the unmodded game.

## Driving

The player's own car rides on tires of ours instead of the physics library's. Each tire grips by the ground under it (road, gravel, dirt, grass, sand), rain, snow, ice, its tread and air, and the weight on it at that moment. The engine, gears, weight, brakes and driven wheels are the real car's:

- the base game's 216 cars: `shared/RVFRoadPhysics/Cars.lua`, 17 kinds of real cars, 14 of them checked against a published road test
- our own vehicles: `RVFVehicles.physics` and `RVFVehicles.engineData`
- any other mod's car keeps its own engine and weight
- `RVFRoadPhysics.register("Base.MyCar", figures)` gives a car figures, in the shape of an entry in `Cars.lua`

Cars that nobody drives, and trailers, stay with the game. "Driving help" in the mod options says how much a steady driver behind the keys saves you from skids.

## Crashes

The driver's machine notices a hit from the car's own motion: where it landed, how much speed it took, and what was hit. The server decides what breaks (`shared/RVFRoadPhysics/Damage.lua`). Parts lose about half of what crash tests say, so a tree at 30 mph dents the truck instead of ending the trip. The game's sandbox option "Damage on impact" still scales it.

Two sandbox switches, "Real driving" and "Real crashes", give either back to the game.

## For other mods

`RVFCrash.addListener(function(vehicle, report) end)` is called on the server (or in single player) before any part is damaged. Later hits of the same crash come again with `followUp`.

| Field | Meaning |
|---|---|
| `id`, `followUp` | number of this crash; true for its later hits |
| `dv`, `speed` | speed lost in this hit and speed just before it, m/s |
| `dvFront` | the part of `dv` along the car, negative when it was slowed |
| `dirX`, `dirZ` | direction the people are thrown, +x left, +z front |
| `zone` | front, frontLeft, frontRight, left, right, rear, rearLeft, rearRight, roof, underbody |
| `hit`, `otherMass` | vehicle, wall, tree or ground; the other vehicle's kg |
| `pulse`, `rolls` | how long the hit lasted, s; quarter turns so far |
| `intrusion` | by seat, 0 to 1, how far the body is pushed into that seat's space |
| `windshieldBroken` | true when it was broken before this hit |

The game's own injuries follow, with `RVFCrash.now` set to the report. A listener that has hurt people itself sets `report.injuriesDone = true` to leave them out.

`RVFRoadPhysics_read(vehicle)` gives the driven car's gear, rpm, speed, weight and, per wheel, ground, water, snow, grip and load; nil when the car isn't on our tires.

How it is built and where the numbers come from: [HOW-IT-WORKS.md](HOW-IT-WORKS.md).
