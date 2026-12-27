# Building and checking our Java add-ons

| Command | What it does | Needs |
| --- | --- | --- |
| `sh tools/java/build-jars.sh check [Mod...]` | Builds the add-ons from `mods/<Section>/<Mod>/42/src` into a temporary folder and compares each with the stored jar, byte for byte | `GAME`, `ZB`, `VIEWPOINT`, `TB` |
| `sh tools/java/build-jars.sh write [Mod...]` | Builds them, replaces the stored jars and updates `built-from.txt` | the same |
| `sh tools/java/check-record.sh` | Without the game: every jar is the one `built-from.txt` records for its sources, the recoil model test passes against the stored jar, and no ZombieBuddy advice uses a member the game's class may not reach (`zb_access_check.py`) | |
| `sh tools/java/neon-check.sh [RVFCompat.jar]` | Loads RVFCompat with the real ZombieBuddy beside the real Viewpoint, and checks where its neon lamps go and how they light the air | `GAME`, `ZB`, `VIEWPOINT` |
| `sh tools/java/limbs-draw-check.sh` | Puts RVFLimbs' patches into the game's classes with the real ZombieBuddy, has Java verify them, and drives the game's own drawing methods: gloves, shoes and held things on a lost limb. `plain` as its argument runs the same on the untouched game, which has to fail | `GAME`, `ZB`, `VIEWPOINT`, `CHECK` |
| `sh tools/java/start-check.sh [RVFCompat.jar]` | Runs the game's own mod loading with the real ZombieBuddy and RVFCompat, and checks which mods load. The mods on its lists are empty stand-ins | `GAME`, `ZB` |
| `sh tools/java/source-hash.sh <folder>` | One fingerprint for every `.java` file under a folder: path and content, in a fixed order | |

All but the last need a Java 25 kit (`JAVA_HOME`, or `javac` on `PATH`). The settings are paths to jars that must not be stored here: `GAME` is `projectzomboid.jar`, `ZB` is `ZombieBuddy.jar`, `VIEWPOINT` is `Viewpoint.jar`, `TB` is True Ballistics' jar. `CHECK` is `PatchApplyCheck.java` from our private engine repository.
