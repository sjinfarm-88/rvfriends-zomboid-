#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}" "${VIEWPOINT:?set VIEWPOINT to Viewpoint.jar}" "${CEILING:?set CEILING to CeilingLights.jar}"
COMPAT="$PWD/mods/Fixes/RVFCompat/42"
JAR="$(realpath "${1:-$COMPAT/media/java/RVFCompat.jar}")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
home="$WORK/home"
mkdir -p "$WORK/test" "$WORK/run/media" "$home/mods/ZombieBuddy/common"
for mod in ZombieBuddy/42 CeilingLights/common CeilingLights/42/media/java RVFCompat/common RVFCompat/42/media/java; do mkdir -p "$home/mods/$mod"; done
"${BIN}javac" -nowarn -d "$WORK/test" -cp "$GAME" tools/java/tests/RVFCompat/CeilingTest.java 2>"$WORK/javac" || { cat "$WORK/javac"; exit 1; }
printf 'name=ZombieBuddy\nid=ZombieBuddy\n' > "$home/mods/ZombieBuddy/42/mod.info"
printf 'name=CeilingLights\nid=CeilingLights\njavaJarFile=media/java/CeilingLights.jar\njavaPkgName=ceilinglights\n' > "$home/mods/CeilingLights/42/mod.info"
cp "$CEILING" "$home/mods/CeilingLights/42/media/java/CeilingLights.jar"
cp "$COMPAT/mod.info" "$home/mods/RVFCompat/42/"
cp "$JAR" "$home/mods/RVFCompat/42/media/java/RVFCompat.jar"
failed=0
for order in "CeilingLights RVFCompat" "RVFCompat CeilingLights"; do
    { printf 'VERSION = 1,\nmods {\n'; printf '    mod = %s,\n' ZombieBuddy $order; printf '}\nmaps {\n}\n'; } > "$home/mods/default.txt"
    echo "== $order"
    (cd "$WORK/run" && "${BIN}java" -javaagent:"$ZB"=policy=allow-all,config_dir="$home/zb" -Djava.awt.headless=true \
        -cp "$WORK/test:$GAME:$VIEWPOINT" CeilingTest "$home") > "$WORK/log" 2>&1 || failed=1
    grep -E '^(ok  |FAIL)|^\[(RVFCompat|CeilingLights)\]|^Exception|ERROR' "$WORK/log" || { tail -20 "$WORK/log"; failed=1; }
done
[ $failed = 0 ] && echo "Ceiling check: all passed"
exit $failed
