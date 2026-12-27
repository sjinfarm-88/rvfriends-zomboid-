# RVF Road Physics

Real driving and real crashes. Needs ZombieBuddy; without its Java file cars drive and crash as in the unmodded game.

## Driving

The player's own car rides on tires of ours instead of the physics library's. Each tire grips by the ground under it (road, gravel, dirt, grass, sand), rain, snow, ice, its tread and air, and the weight on it at that moment. The engine, gears, weight, brakes and driven wheels are the real car's:

- the base game's 216 cars: `shared/RVFRoadPhysics/Cars.lua`, 17 kinds of real cars, 14 of them checked against a published road test
- our own vehicles: `RVFVehicles.physics` and `RVFVehicles.engineData`
- any other mod's car keeps its own engine and weight
- wear from RVF Roadworthy counts: weaker brakes and engine, a slipping gearbox, a coach held to walking speed
- `RVFRoadPhysics.register("Base.MyCar", figures)` gives a car figures, in the shape of an entry in `Cars.lua`: kg, meters, rpm and lb-ft; `tested` is a road test of the real car, 0 to 60 mph in s, then the quarter mile in s and mph

Cars that nobody drives, and trailers, stay with the game. "Driving help" in the mod options says how much a steady driver behind the keys saves you from skids. In a tight turn that driver lifts off the gas, so a U-turn takes as much room as the real car needs.

## Crashes

The driver's machine notices a hit from the car's own motion: where it landed, how much speed it took, and what was hit. The server decides what breaks (`shared/RVFRoadPhysics/Damage.lua`). Parts lose about half of what crash tests say, so a tree at 30 mph dents the truck instead of ending the trip. The game's sandbox option "Damage on impact" still scales it.

Bolt-on guards and bumpers of RVF Vehicles keep part of a light hit off the truck, up to half with the steel winch bumper. They help fully up to about 10 mph lost and not at all from about 25 mph, they get dented themselves, and a broken one does nothing. Zombies, people and animals always count as light hits.

Burnt wrecks are no longer glued to the road. A pickup shoves a car's wreck aside and can tow it; a small car struggles with a heavy one.

## The winch

The steel winch bumper of our Ford Ranger pulls. Right-click a wreck, a car or a tree within 30 squares and choose the winch: your character takes the hook from the bumper, walks the rope over and ties it on. "Reel in", "Stop the winch" and "Take the hook off" are in the right-click menu and in the vehicle wheel, at the truck, at the load and in the seat.

- What is lighter or stands less firmly comes. A wreck comes to the truck, a parked van stays and the truck slides to it, and a tree pulls the truck out of the mud.
- It stops by itself when the load is at the bumper or doesn't move any more, and about five seconds after whoever reels it in has gone out of sight.
- Two trucks can pull at the same load. The menu then says which truck each entry belongs to.
- When the tree is cut down, the hook comes home.
- The menu says why it can't be done: rope too short, a wall in between, a flat battery, a broken bumper, a thin tree, another floor.
- It takes real power: a light wreck a twentieth of the battery, a van on its brakes a third. A running engine charges it meanwhile.
- Zombies hear it within 20 squares. Whoever runs with the hook lets go of it.
- It also rolls a car back onto its wheels.

## Putting a rolled car back on its wheels

A car that lies on its side or roof offers three ways in the vehicle wheel and the right-click menu. What is missing is written there.

| Way | Needs | Takes |
|---|---|---|
| Push it over | people at the car: each manages 45 kg plus 15 per level of Strength, and the car asks for a fifth of its weight. A hatchback takes two, a sedan three | 5 s |
| Jack it up | a car jack and two planks, which you keep; at most 2,400 kg | about 20 minutes of a one-hour day, less with Strength and Mechanics |
| Pull it over | a rope or heavy chain, which you keep, and another vehicle within 10 squares with its engine running and at least half the weight. Or a truck with a working winch that stands on the same floor within its 30 squares, with its hook on the bumper and nothing in between, and nothing else. That takes a fifteenth of its battery | 10 s |

The car rolls away from the people. Pushing and jacking cost breath and a stiff back, and all three can be heard. If something is missing at the end, because a helper walked off for example, the car stays where it is and nothing is spent.

`RVFVehicles.fitted(vehicle, "RVFFront")` with `winch` (kg) and `line` (squares) makes any vehicle's bumper a winch. Its script needs an attachment `winch` where the rope comes out.

## Switches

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
