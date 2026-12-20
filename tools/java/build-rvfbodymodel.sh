#!/bin/sh
# Builds RVF Body Model's jar from installer/RVFBodyModel/42/src and compares it with the stored one.
#   sh tools/java/build-rvfbodymodel.sh check   rebuild into a temporary folder and compare, byte for byte
#   sh tools/java/build-rvfbodymodel.sh write   rebuild and replace the stored jar (then pin its SHA-256 in tools/check.ps1)
# Needs OpenJDK 25.0.5.1 from Ubuntu (JAVA_HOME or javac on PATH; another kit writes another Created-By line)
# and the jars it compiles against, which must not be stored here: GAME (42.23 projectzomboid.jar), ZB (ZombieBuddy 2.3.4).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
MODE="${1:-check}"
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}"
SRC=installer/RVFBodyModel/42/src
JAR=installer/RVFBodyModel/42/media/java/client/RVFBodyModel.jar
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/classes"
find "$SRC" -name '*.java' | sort > "$WORK/files"
"${BIN}javac" --release 21 -Xlint:all -Xlint:-classfile -Xlint:-options -proc:none -nowarn \
    -cp "$GAME:$ZB" -d "$WORK/classes" @"$WORK/files"
"${BIN}jar" --create --file "$WORK/built.jar" --date 2026-12-20T00:00:00Z -C "$WORK/classes" rvfbodymodel
if cmp -s "$WORK/built.jar" "$JAR"; then
    echo "same   $JAR"
elif [ "$MODE" = write ]; then
    cp "$WORK/built.jar" "$JAR"
    echo "built  $JAR $(sha256sum "$JAR" | cut -d' ' -f1)"
else
    echo "DIFFER $JAR: rebuild it with: sh tools/java/build-rvfbodymodel.sh write"
    exit 1
fi
