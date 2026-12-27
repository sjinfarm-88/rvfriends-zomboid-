# How RVF Road Physics works

## The library underneath

- The game's vehicles are ray-cast vehicles of its closed physics library, moved in steps of 0.01 s.
- The library ignores the grip the game sends for each wheel (rain, worn tires, off road). It reads the friction of the car's script at the moment the wheels are sent, and only then. `Slick` makes that friction 0 for that one call, so the library's tires slide freely and ours do the work.
- One spring never pushes with more than 6000 N, so a vehicle above 2400 kg sinks onto its belly. `Drive.carry` adds what is missing.
- The game stops every vehicle at 34 m/s (76 mph), so that the map can load ahead.
- A burnt wreck has no wheels. The game holds every such wreck still each frame, and the library rubs its box over the road with almost four times its weight. `Wreck` undoes the first near a driven car, and `Skid` carries the box a few centimeters above the road and rubs it as sheet steel does.
- The library gives a box as light as a burnt wreck most of a hit as a throw into the air, up to 10 m high. `Skid` takes that away at the wreck's lower corners: none may rise faster than would bring it half a metre above the road. The push along the road stays, so the wreck slides instead.
- The library notes that a vehicle touched something. That note adds up over the steps until somebody reads it, and reading it wipes it. The game reads it once, at the end of each frame, so `Road` measures the last step's blow before the frame ends, while the note still belongs to it. Without that note nothing counts as a hit, not even a car standing right next to ours.
- A car handed back to the game gets the library's full grip at once. One that slides sideways would trip over its tires.
- The library pushes with both driven wheels, so the game's engine force counts twice.

## Files

| File | Does |
|---|---|
| `Patch_*`, `Road` | where we hook into the game, and what runs each frame and step; a car whose tires come to no sensible force goes back to the game alone and stays there until the next start, on any other error everything does |
| `Rig` | one driven car: keys, engine, tires, load, the state of its parts |
| `Hands` | the steady driver behind the keys |
| `Drive`, `Tire`, `Ground`, `Weather` | grip, load on each wheel, leaning, water, snow, ice |
| `Power` | engine curve, gears, clutch or torque converter |
| `Watch`, `Impact`, `Blow`, `Crash`, `Obstacle` | noticing a hit from the car's own motion, where it landed and what was hit |
| `Raising`, `Heave`, `Lying` | rolling a car back on its wheels, and where people stand for it |
| `Wreck`, `Skid`, `Rest` | burnt wrecks that slide when they are shoved or towed, and that we keep until they lie still |
| `Winch`, `Cable`, `End` | who pulls whom, and how hard at which speed |
| `Rope`, `Strand` | the rope and its hook as they are seen |
| `Winch.lua`, `Winches.lua`, `RVFWinchHook.lua`, `Ropes.lua`, `WinchMenu.lua` | what a winch can be tied to, the server's list of ropes, the work with the hook, what each machine shows, the menus |
| `Upright.lua`, `RVFRightVehicle.lua`, `UprightMenu.lua` | what the three ways need and cost, the work itself, the menus |
| `Cars.lua`, `Figures.lua`, `Figures` | the real figures, how a vehicle gets them, and the check that they are possible |
| `Damage.lua`, `Crashes.lua` | what a hit breaks, decided on the server |

`Drive`, `Tire`, `Hands`, `Power`, `Impact`, `Skid`, `Rest` and `Cable` use no class of the game, so they can be tried outside it.

## Units and order

- Metres, kilograms, newtons, seconds and radians.
- Wheels come as front left, front right, rear left, rear right. `left` and `front` count up toward the driver's side and the hood, so a turn to the left is positive.
- Rain, snow, ice and a tire's `baldness` run from 0 (dry, new) to 1. A gear of -1 is reverse, 0 neutral.
- Places on the body in a crash report run from -1 to 1: `atLeft` 1 is the driver's side, `atFront` 1 the front bumper.
- `Figures.lua` gives the same table for a vehicle until its engine or gearbox changes, because Java recognizes figures by their table.
- `Figures` checks a table when it first reads it. A vehicle with an impossible figure, such as a wheel without a radius, drives without its figures, as an unknown vehicle does, and the log names the vehicle and the figure once.

## Who has a car when

- We have a car while its driver is a player of this machine. When the driver gets out or dies while it slides sideways and moves faster than 3 m/s, we keep it with nobody at the keys, until it no longer slides or is slower than that.
- When another machine takes a car over, it leaves our hands in the same frame.
- We have a burnt wreck from the moment a driven car comes near until it lies still, also when that car is long gone.

## The winch's pull

- The rope comes in at the speed of a real winch for its load, and pulls less the faster it comes in.
- When the load or the truck pulls the rope out, the drum's brake holds it with up to the full pull.
- Speed across the rope counts like speed along it, so a load that swings around is not pulled faster and faster. The brake holds only what goes out faster than it swings.
- The pull grows from nothing to full in a tenth of a second at the quickest.

## On a server

The driver's machine moves the car, as in the game, and the car on its tow bar too, whoever sits at that one's wheel. So that driver reports the crashes of both. A rolled car has no driver: the machine of the player who rights it takes it over with the game's own message for a bumped parked car, and the server takes it back a second after it stopped moving.

The server keeps the list of winch ropes and takes the power out of the battery. The machine of the player who reels moves both vehicles, the same way as with a rolled car; everybody else sees the rope. That machine reports the current twice a second; after five seconds without a report the server stops the winch. Ropes aren't saved: after a restart the hook is back on the bumper.

The game sends nothing to a server before the first tick, so a player who joins asks for the ropes from then on, every three seconds until the server has answered. A vehicle that comes into view arrives with its hook on the bumper; the player's machine hides it when it lays the rope.

Whether a car can be righted is checked again when the work is done, on the server if there is one. The server runs without our Java part, so what it needs is written in Lua.

Joining a server starts the game's Lua anew, and our Java functions can be missing there afterwards. `Lua.keepKnown` looks once for each start and gives them back.

## Where the numbers come from

- Grip on dry and wet road: brake tests of the Ford Ranger EV and Chevrolet S-10. Loose gravel holds a locked wheel better than a rolling one: NHTSA, nine vehicles.
- Water costs grip with the square of the speed, and a worn tire far more: Tire Rack stopped 45 ft later at 4/32 in of tread and 71 ft later at 2/32 in than on new tires.
- Snow and ice: VTI and the US Army's cold regions laboratory. Half-worn tires lose about 15% on snow: Consumer Reports.
- Trucks and buses above 4.5 t stop from 60 mph in 240 to 330 ft with drum brakes: NHTSA.
- The base game's cars: makers' weights, engine ratings, gears and axles of the real models, and one magazine or police test per kind to check against. Weight balance, height of the weight, drag and the torque between the makers' ratings are our estimates.
- Our own vehicles: NHTSA's inertia measurements and Transport Canada's specifications, as their own files say.
- Crash depth: nothing below about 5 mph, about half a metre at 30 mph into a wall.
- Winch: speed, current and pull of the Warn M8000 (Warn's data sheet), five times as fast so that a pull takes half a minute. The battery holds 60 amp-hours, our assumption, and gives the current the real time would take.
- Righting a car: by our reckoning, lifting the roof edge of a sedan on its side takes about a third of its weight. Rocking it helps, so the game asks for a fifth. Fire crews roll cars over with winches (Fire Engineering).

## Checks

- `tools/lua-tests/roadphysics_test.lua`: figures, damage, messages, options, righting a car, the winch from the menu to the flat battery.
- `tools/lua-tests/roadphysics_two_players_test.lua`: a server and players with a Lua of their own each, messages in between: joining, a player who leaves, what the server charges.
- The physics was tried on the game's own library outside the game: 18 vehicles against road tests, steering by key on dry road, rain and snow, and crashes into walls, a tree and parked cars. The winch pulled two wrecks, a parked car, a 3 t van and the truck itself to a tree, in 17 to 48 seconds. Four cars were rolled back from their roofs in 2 to 3 seconds, 2 to 3 m away from the people.
- Hits on the same library: 3400 drives into walls and trees at 10 to 144 frames a second were all noticed. Three cars hit three burnt wrecks 648 times at 29 to 74 mph: no lower corner of a wreck came higher than 0.9 m, none stayed on its side or in the air, and 3 of the cars overturned, against 6 in the unmodded game. Seventeen cars were left by their driver in 1666 slides: 3 overturned, all of them a big pickup with 900 kg on board, which also tips with its driver in. With 500 kg it did not, and its bed holds 130 in the game.
