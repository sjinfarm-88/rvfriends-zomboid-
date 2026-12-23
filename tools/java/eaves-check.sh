#!/bin/sh
# Loads RVFRoofEaves with the real ZombieBuddy beside the real Viewpoint, and checks which roof edges get a board and where it goes.
#   sh tools/java/eaves-check.sh [RVFRoofEaves.jar]
# Needs GAME, ZB, VIEWPOINT and a Java 25 kit, as tools/java/build-jars.sh does.
set -eu
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}" "${VIEWPOINT:?set VIEWPOINT to Viewpoint.jar}"
MOD="$PWD/mods/Fixes/RVFRoofEaves/42"
JAR="$(realpath "${1:-$MOD/media/java/client/RVFRoofEaves.jar}")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
home="$WORK/home"
mkdir -p "$WORK/test" "$WORK/run/media" "$WORK/models" "$home/mods/RVFRoofEaves/42/media/java/client" "$home/mods/RVFRoofEaves/common"
"${BIN}javac" -nowarn -d "$WORK/test" -cp "$GAME:$VIEWPOINT" tools/java/tests/RVFRoofEaves/EavesTest.java
for needed in ZombieBuddy Viewpoint ViewpointRoofs; do
    mkdir -p "$home/mods/$needed/42" "$home/mods/$needed/common"
    printf 'name=%s\nid=%s\n' $needed $needed > "$home/mods/$needed/42/mod.info"
done
cp "$MOD/mod.info" "$home/mods/RVFRoofEaves/42/"
cp "$JAR" "$home/mods/RVFRoofEaves/42/media/java/client/RVFRoofEaves.jar"
printf 'VERSION = 1,\nmods {\n    mod = ZombieBuddy,\n    mod = Viewpoint,\n    mod = ViewpointRoofs,\n    mod = RVFRoofEaves,\n}\nmaps {\n}\n' > "$home/mods/default.txt"
failed=0
(cd "$WORK/run" && "${BIN}java" -javaagent:"$ZB"=policy=allow-all,config_dir="$home/zb" -Djava.awt.headless=true \
    -cp "$WORK/test:$GAME:$VIEWPOINT" EavesTest "$home" "$WORK/models") > "$WORK/log" 2>&1 || failed=1
grep -E '^(ok  |FAIL)|^\[RVFRoofEaves\]|^Exception|ERROR' "$WORK/log" || failed=1
[ $failed = 0 ] && echo "Eaves check: all passed" || tail -20 "$WORK/log"
exit $failed
