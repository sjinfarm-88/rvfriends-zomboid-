# Vehicles

Driving in Viewpoint, and what vehicles need. Versions are on the [front page](../../README.md#our-mods).

## [RVF Driving View](RVFDrivingView)

Our own ZombieBuddy add-on for Viewpoint: easier to see while driving. A trailer that hides your vehicle from the third-person camera turns see-through, and one the camera ends up inside turns to faint glass, without anyone or anything in it, and keeps its shadow; first person gets a seat height for each kind of vehicle, and a look-back key shows the view back along the vehicle's side. It changes no file of any other mod. The jar and its source.

## [RVF Roadworthy](RVFRoadworthy)

Our own mod, written from scratch: trucks, buses, coaches and trailers need the care they need in real life. Air brakes run on real air pressure, a split hose or an empty tank locks the spring brakes, and air and electric trailers brake with the vehicle that pulls them. Diesel and gasoline engines need their oil, filters, coolant and belts, unless another engine mod already looks after them. Alternators, starters, pumps and radiators wear out, diesels need help in deep cold, diesel fuel comes from marked pumps, and a hoist found in the world swaps engines. Repair shops have two-post lifts that really raise a vehicle; one can be hauled home or welded, and shop tools save time on the jobs they suit. Used parts come off other vehicles and keep their miles. Every vehicle has its own dash with the gauges it would really have. Seven manuals and a binder explain each job. Services fall due at real distances and dates and take real shop hours on the game's clock. Every such figure, with its source, is in `42/media/lua/shared/RVFRoadworthy/Schedule.lua`. The jar (hooks in the game's `CarController` and in how a raised vehicle is drawn) and its source.

## [RVF Wiper Menu](RVFWiperMenu)

Our own Lua mod: Viewpoint - Wipers & Wet Glass's wiper mode and washer on the vehicle menu (V), next to its wiper key. It sends the same messages the wiper key sends and changes no file of that mod.

## [RVF Seat Belts](RVFSeatBelts)

Our own mod: tap B in a vehicle seat to buckle up, or pick it on the vehicle menu (V). A shoulder belt halves a crash's injuries, a lap belt helps less, and each seat has the belt of its time. It runs on its own. With RVF Body on the list a belt also lowers the chance of a concussion, and with RVF Road Physics it matters which side was hit. The jar and its source.
