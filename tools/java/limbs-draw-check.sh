#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}" "${VIEWPOINT:?set VIEWPOINT to Viewpoint.jar}" "${CHECK:?set CHECK to PatchApplyCheck.java}"
JAR="$PWD/mods/Body/RVFLimbs/42/media/java/client/RVFLimbs.jar"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/check" "$WORK/patched" "$WORK/unsigned" "$WORK/run"
unzip -q "$GAME" 'zombie/*' 'jassimp/*' -d "$WORK/unsigned"
LIBS="$WORK/unsigned:$GAME:$ZB:$VIEWPOINT:$JAR"
"${BIN}javac" -nowarn -cp "$LIBS" -d "$WORK/check" "$CHECK" tools/java/tests/RVFLimbs/DrawTest.java tools/java/tests/RVFLimbs/FitTest.java 2>"$WORK/javac.log" || { cat "$WORK/javac.log"; exit 1; }
mkdir "$WORK/slow"
find tools/java/tests/RVFLimbs/slowfile -name '*.java' >"$WORK/slowfiles"
"${BIN}javac" -nowarn -cp "$LIBS" -d "$WORK/slow" @"$WORK/slowfiles"
PATCHED=""
if [ "${1:-}" != plain ]; then
    "${BIN}java" -Djdk.attach.allowAttachSelf=true -cp "$WORK/check:$GAME:$ZB:$VIEWPOINT:$JAR" PatchApplyCheck build "$JAR" "$WORK/patched" >"$WORK/build.log" 2>&1 || { cat "$WORK/build.log"; exit 1; }
    "${BIN}java" -cp "$WORK/check:$WORK/patched:$LIBS" PatchApplyCheck verify "$WORK/patched"
    PATCHED="$WORK/patched:"
fi
cd "$WORK/run"
"${BIN}java" -cp "$WORK/check:$PATCHED$LIBS" DrawTest
"${BIN}java" -cp "$WORK/check:$PATCHED$LIBS" FitTest
"${BIN}java" -cp "$WORK/slow:$WORK/check:$LIBS" FitTest together
