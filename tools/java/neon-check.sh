#!/bin/sh
# Loads RVFCompat with the real ZombieBuddy beside the real Viewpoint, and checks where its neon lamps go and how they light the air.
#   sh tools/java/neon-check.sh [RVFCompat.jar]
# Needs GAME, ZB, VIEWPOINT and a Java 25 kit, as tools/java/build-jars.sh does.
set -eu
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}" "${VIEWPOINT:?set VIEWPOINT to Viewpoint.jar}"
COMPAT="$PWD/mods/Fixes/RVFCompat/42"
JAR="$(realpath "${1:-$COMPAT/media/java/RVFCompat.jar}")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
home="$WORK/home"
mkdir -p "$WORK/test" "$WORK/run/media" "$home/mods/ZombieBuddy/42" "$home/mods/ZombieBuddy/common" "$home/mods/RVFCompat/42/media/java" "$home/mods/RVFCompat/common"
"${BIN}javac" -nowarn -d "$WORK/test" -cp "$GAME:$VIEWPOINT" tools/java/tests/RVFCompat/NeonTest.java
printf 'name=ZombieBuddy\nid=ZombieBuddy\n' > "$home/mods/ZombieBuddy/42/mod.info"
cp "$COMPAT/mod.info" "$home/mods/RVFCompat/42/"
cp "$JAR" "$home/mods/RVFCompat/42/media/java/RVFCompat.jar"
printf 'VERSION = 1,\nmods {\n    mod = ZombieBuddy,\n    mod = RVFCompat,\n}\nmaps {\n}\n' > "$home/mods/default.txt"
failed=0
(cd "$WORK/run" && "${BIN}java" -javaagent:"$ZB"=policy=allow-all,config_dir="$home/zb" -Djava.awt.headless=true \
    -cp "$WORK/test:$GAME:$VIEWPOINT" NeonTest "$home") > "$WORK/log" 2>&1 || failed=1
grep -E '^(ok  |FAIL)|^\[RVFCompat\]|^Exception|ERROR' "$WORK/log" || failed=1
[ $failed = 0 ] && echo "Neon check: all passed" || tail -20 "$WORK/log"
exit $failed
