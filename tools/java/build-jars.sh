#!/bin/sh
# Builds our Java add-ons from mods/<Section>/<Mod>/42/src and compares each with the jar stored beside it.
#   sh tools/java/build-jars.sh check [Mod...]   rebuild into a temporary folder and compare, byte for byte
#   sh tools/java/build-jars.sh write [Mod...]   rebuild, replace the stored jar, update tools/java/built-from.txt
# Needs a Java 25 kit (JAVA_HOME or javac on PATH) and the jars we compile against, none of which may be stored here:
#   GAME (projectzomboid.jar), ZB (ZombieBuddy.jar), VIEWPOINT (Viewpoint.jar), TB (True Ballistics' jar).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
MODE="${1:-check}"; [ $# -gt 0 ] && shift
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}" "${VIEWPOINT:?set VIEWPOINT to Viewpoint.jar}" "${TB:?set TB to True Ballistics jar}"
DATE=2026-12-20T00:00:00Z
RECORD=tools/java/built-from.txt
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mods="$*"
[ -n "$mods" ] || mods="$(ls -d mods/*/*/42/src | cut -d/ -f3)"
failed=0
for mod in $mods; do
    src="$(ls -d mods/*/"$mod"/42/src)"
    jar="$(find "${src%/src}/media/java" -name '*.jar')"
    out="$WORK/$mod"
    mkdir -p "$out/classes"
    find "$src" -name '*.java' | sort > "$out/files"
    "${BIN}javac" --release 21 -Xlint:all -Xlint:-classfile -Xlint:-options -proc:none -nowarn \
        -cp "$GAME:$ZB:$VIEWPOINT:$TB" -d "$out/classes" @"$out/files" 2>"$out/javac.log" || { cat "$out/javac.log"; failed=1; continue; }
    (cd "$out/classes" && find . -type f | sort | sed 's|^\./||' > ../entries)
    "${BIN}jar" --create --file "$out/built.jar" --date "$DATE" -C "$out/classes" $(cd "$out/classes" && ls)
    if cmp -s "$out/built.jar" "$jar"; then
        echo "same   $mod: $jar"
    elif [ "$MODE" = write ]; then
        cp "$out/built.jar" "$jar"
        echo "built  $mod: $jar"
    else
        mkdir -p "$out/stored" && (cd "$out/stored" && "${BIN}jar" xf "$OLDPWD/$jar")
        differ="$(cd "$out/classes" && for c in $(cat ../entries); do cmp -s "$c" "../stored/$c" || echo "$c"; done)"
        echo "DIFFER $mod: $jar${differ:+ (classes: $(echo $differ))}"
        failed=1
    fi
    if [ "$MODE" = write ]; then
        line="$mod $(sh tools/java/source-hash.sh "$src") $(sha256sum "$jar" | cut -d' ' -f1)"
        grep -v "^$mod " "$RECORD" 2>/dev/null > "$WORK/record" || true
        echo "$line" >> "$WORK/record"
        sort "$WORK/record" > "$RECORD"
    fi
done
exit $failed
