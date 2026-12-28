# Building and checking our Java add-ons

| Command | What it does | Needs |
| --- | --- | --- |
| `sh tools/java/build-jars.sh check [Mod...]` | Builds the add-ons from `mods/<Section>/<Mod>/42/src` into a temporary folder and compares each with the stored jar, byte for byte | `GAME`, `ZB`, `VIEWPOINT`, `TB` |
| `sh tools/java/build-jars.sh write [Mod...]` | Builds them, replaces the stored jars and updates `built-from.txt` | the same |
| `sh tools/java/check-record.sh` | Without the game: every jar is the one `built-from.txt` records for its sources, the recoil model test passes against the stored jar, and no ZombieBuddy advice uses a member the game's class may not reach (`zb_access_check.py`), and every jar's patches were seen going in (`patches_in.py check .`) | |
| `python3 tools/java/patches_in.py write . <jar>...` | Has ZombieBuddy put each jar's patches into the game's classes, has Java verify them, and records the pass in `tools/patches-in.txt`. Run it after every build | `CHECK`, `GAME`, `ZB`, `VIEWPOINT`, for a patch of another mod `OTHERS` |
| `sh tools/java/eaves-check.sh [RVFRoofEaves.jar]` | Loads RVFRoofEaves with the real ZombieBuddy beside the real Viewpoint, and checks which roof edges get a board or a slope and where it goes, on stand-in models | `GAME`, `ZB`, `VIEWPOINT` |
| `sh tools/java/neon-check.sh [RVFCompat.jar]` | Loads RVFCompat with the real ZombieBuddy beside the real Viewpoint, and checks where its neon lamps go and how they light the air | `GAME`, `ZB`, `VIEWPOINT` |
| `sh tools/java/limbs-draw-check.sh` | Puts RVFLimbs' patches into the game's classes with the real ZombieBuddy, has Java verify them, and drives the game's own drawing methods: gloves, shoes and held things on a lost limb. `plain` as its argument runs the same on the untouched game, which has to fail | `GAME`, `ZB`, `VIEWPOINT`, `CHECK` |
| `sh tools/java/ceiling-check.sh [RVFCompat.jar]` | Loads RVFCompat with the real ZombieBuddy beside the real Ceiling Lights and Viewpoint, and checks that a lamp on a deep level no longer turns its roof heights off | `GAME`, `ZB`, `VIEWPOINT`, `CEILING` |
| `sh tools/java/start-check.sh [RVFCompat.jar]` | Runs the game's own mod loading with the real ZombieBuddy and RVFCompat, and checks which mods load. The mods on its lists are empty stand-ins | `GAME`, `ZB` |
| `sh tools/java/source-hash.sh <folder>` | One fingerprint for every `.java` file under a folder: path and content, in a fixed order | |

All but the last need a Java 25 kit (`JAVA_HOME`, or `javac` on `PATH`). The settings are paths to jars that must not be stored here: `GAME` is `projectzomboid.jar`, `ZB` is `ZombieBuddy.jar`, `VIEWPOINT` is `Viewpoint.jar`, `TB` is True Ballistics' jar, `CEILING` is `CeilingLights.jar`, `OTHERS` is the jars of other mods whose classes get patched, with `:` between them. `CHECK` is `tools/PatchApplyCheck.java` of the coach repository.
