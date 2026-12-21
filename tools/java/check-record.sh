#!/bin/sh
# Without the game: every jar of ours is the one tools/java/built-from.txt records for its sources, and the
# recoil model test passes against the stored jar. A source change without a rebuild fails here.
# No ZombieBuddy advice of ours uses a member of ours that the game's class may not reach (zb_access_check.py).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
RECORD=tools/java/built-from.txt
failed=0
for src in installer/*/42/src; do
    mod="$(echo "$src" | cut -d/ -f2)"
    jar="$(find "installer/$mod/42/media/java" -name '*.jar')"
    line="$(grep "^$mod " "$RECORD" || true)"
    if [ -z "$line" ]; then echo "FAIL  $mod has Java sources but no line in $RECORD"; failed=1; continue; fi
    want_src="$(echo "$line" | cut -d' ' -f2)"; want_jar="$(echo "$line" | cut -d' ' -f3)"
    got_src="$(sh tools/java/source-hash.sh "$src")"; got_jar="$(sha256sum "$jar" | cut -d' ' -f1)"
    if [ "$got_src" != "$want_src" ]; then echo "FAIL  $mod: its sources changed since the jar was built; run tools/java/build-jars.sh write $mod"; failed=1
    elif [ "$got_jar" != "$want_jar" ]; then echo "FAIL  $mod: $jar is not the jar built from these sources"; failed=1
    else echo "ok    $mod: jar built from these sources"; fi
done
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
RECOIL=installer/RVFRecoil/42/media/java/client/RVFRecoil.jar
"${BIN}javac" -nowarn -d "$WORK" -cp "$RECOIL" tools/java/tests/RVFRecoil/ModelTest.java
"${BIN}java" -cp "$WORK:$RECOIL" rvfriends.recoil.ModelTest > "$WORK/model.log" 2>&1 || failed=1
grep -E "FAIL|===" "$WORK/model.log"
grep -q "=== model: [0-9]* passed, 0 failed ===" "$WORK/model.log" || failed=1
python3 tools/java/zb_access_check.py installer || failed=1
exit $failed
