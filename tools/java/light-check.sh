#!/bin/sh
# Runs the game's own classes and ZombieBuddy with RVFBody on them: GAME=projectzomboid.jar ZB=ZombieBuddy.jar JAVA_HOME=...
set -e
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
MODS="$WORK/home/mods"
mkdir -p "$WORK/test" "$WORK/run/media" "$MODS/ZombieBuddy/42" "$MODS/ZombieBuddy/common" "$MODS/RVFBody/common" "$MODS/RVFBody/42/media/java"
"${BIN}javac" -nowarn -d "$WORK/test" -cp "$GAME" tools/java/tests/RVFBody/*.java
printf 'name=ZombieBuddy\nid=ZombieBuddy\n' > "$MODS/ZombieBuddy/42/mod.info"
cp mods/Body/RVFBody/42/mod.info "$MODS/RVFBody/42/"
cp mods/Body/RVFBody/42/media/java/RVFBody.jar "$MODS/RVFBody/42/media/java/"
cd "$WORK/run"
for test in LightTest CalmTest; do
    "${BIN}java" "-javaagent:$ZB=policy=allow-all,config_dir=$WORK/home/zb" -Djava.awt.headless=true -cp "$WORK/test:$GAME" $test "$WORK/home" > "$WORK/log" 2>&1 || { grep -E "^ok|^FAIL|Exception|at zombie|at rvf" "$WORK/log"; exit 1; }
    grep -E "^ok|^FAIL|\[RVFBody\]" "$WORK/log"
done
