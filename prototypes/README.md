# Prototypes

Add-ons we are still trying out. The setup copies nothing from here, so friends don't get them, and their jars are not stored.

## RVFNormalMaps

Normal maps for 3D models and vehicles in Project Viewpoint 0.1.7.2 (game 42.23), as a ZombieBuddy add-on. No Viewpoint file is changed or stored here.

- **A map**: `Foo_n.png` next to the colour texture `Foo.png`, tangent space, green up (Blender's bake defaults), 8-bit RGB, same UVs, up to 2048. Bake it in Blender's own tangent space (MikkTSpace). Models without one look exactly as before.
- **Shining parts**: where the map is white (red, green and blue all 224 or more, which no direction is), the model shines by itself: it is drawn in its colour texture's own colour, day and night, without relief. It casts no light on other things. Such a map takes two places.
- **How it works**: `Patch_ShaderRead` adds the map lookup to `model.vert`, `model_gbuffer.frag` and `vehicle_gbuffer.frag` as Viewpoint reads them. `Patch_DrawTextures` runs once a frame, looks up each draw's map and puts its number in bits 16 and up of the draw's flags (Viewpoint uses the bits below). The maps sit in two texture arrays: up to 1024 pixels on unit 62 (3 MB of video memory each), larger ones on unit 63 (11 MB each), at most 63 of each. Files with the same content share one place. The add-on first asks the graphics driver to compile its lines on their own. If the driver refuses, a shader's known lines are not there, or anything goes wrong, Viewpoint stays as it was.
- **Which map**: the name of the colour texture. Clothes, bodies, weapons and items that the game mixes at run time (blood, dirt, dye, holes, fluids) use the name of the texture they started from; bodies use `Body/<skin>_n.png`. Clothes painted on the skin show the body's map, so keep that one soft. `Foo_A`, `Foo_B` and `Foo_C` without a map of their own share `Foo_n.png`.
- **Settings**: Viewpoint's window, World, Normal maps: the switch, and "Measure their frame cost", which blinks the relief for 20 seconds and writes the cost to `console.txt`.
- **Build**: a Java 25 kit, `javac --release 21 -proc:none` against the game's, ZombieBuddy's and Viewpoint's jars, packed as `42/media/java/client/RVFNormalMaps.jar`.
- **Checked offline on 2026-12-23** with Viewpoint's own shader files on software OpenGL: relief directions within 0.6 degrees of the exact answer (mirrored UVs and mirrored models too), within 0.4 degrees on 99% of the tour coach's outside, models without a map identical to before, 25 of the 32 texture slots used, under 0.1 ms of processor time for 3,000 models.
- **Not checked**: anything in the running game, including the graphics card's cost. Glass and Minecraft shader packs don't get the relief.
