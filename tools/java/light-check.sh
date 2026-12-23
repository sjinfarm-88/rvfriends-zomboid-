#!/bin/sh
# Runs the game's own classes and ZombieBuddy with RVFBody on them: GAME=projectzomboid.jar ZB=ZombieBuddy.jar JAVA_HOME=...
set -e
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
MODS="$WORK/home/mods"
mkdir -p "$WORK/test" "$WORK/run/media" "$MODS/ZombieBuddy/42" "$MODS/ZombieBuddy/common" "$MODS/RVFBody/common" "$MODS/RVFBody/42/media/java/client"
"${BIN}javac" -nowarn -d "$WORK/test" -cp "$GAME" tools/java/tests/RVFBody/LightTest.java
printf 'name=ZombieBuddy\nid=ZombieBuddy\n' > "$MODS/ZombieBuddy/42/mod.info"
cp mods/Body/RVFBody/42/mod.info "$MODS/RVFBody/42/"
cp mods/Body/RVFBody/42/media/java/client/RVFBody.jar "$MODS/RVFBody/42/media/java/client/"
cd "$WORK/run"
"${BIN}java" "-javaagent:$ZB=policy=allow-all,config_dir=$WORK/home/zb" -Djava.awt.headless=true -cp "$WORK/test:$GAME" LightTest "$WORK/home" > "$WORK/log" 2>&1 || { grep -E "^ok|^FAIL|Exception|at zombie" "$WORK/log"; exit 1; }
grep -E "^ok|^FAIL|\[RVFBody\]" "$WORK/log"
