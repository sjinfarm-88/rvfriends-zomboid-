#!/bin/sh
# Starts the game's own mod loading with the real ZombieBuddy and RVFCompat, and checks which mods load.
#   sh tools/java/start-check.sh [RVFCompat.jar]
# Needs GAME, ZB and a Java 25 kit, as tools/java/build-jars.sh does. The mods on the lists are empty stand-ins.
set -eu
cd "$(dirname "$0")/../.."
BIN="${JAVA_HOME:+$JAVA_HOME/bin/}"
: "${GAME:?set GAME to projectzomboid.jar}" "${ZB:?set ZB to ZombieBuddy.jar}"
COMPAT="$PWD/mods/Fixes/RVFCompat/42"
JAR="$(realpath "${1:-$COMPAT/media/java/RVFCompat.jar}")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/test" "$WORK/fixture/src/fixture" "$WORK/run/media"
"${BIN}javac" -nowarn -d "$WORK/test" -cp "$GAME" tools/java/tests/RVFCompat/StartTest.java
cat > "$WORK/fixture/src/fixture/Main.java" <<'JAVA'
package fixture;
public class Main {
    public static void main(String[] args) {
        System.setProperty("fixture.loaded", String.valueOf(Integer.getInteger("fixture.loaded", 0) + 1));
    }
}
JAVA
"${BIN}javac" -d "$WORK/fixture/classes" "$WORK/fixture/src/fixture/Main.java"
"${BIN}jar" --create --file "$WORK/fixture/fixture.jar" -C "$WORK/fixture/classes" fixture

mod() { # id, more mod.info lines
    mkdir -p "$home/mods/$1/42" "$home/mods/$1/common"
    printf 'name=%s\nid=%s\n%b' "$1" "$1" "${2:-}" > "$home/mods/$1/42/mod.info"
}
failed=0
try() { # what, default|server, versionMax, requires, list to load, expected
    home="$WORK/home$((n = ${n:-0} + 1))"
    mod ZombieBuddy; mod First; mod Viewpoint; mod Last
    mod ViewpointVisualFixes "versionMax=$3\nrequire=\\\\$4\njavaJarFile=media/java/fixture.jar\njavaPkgName=fixture\n"
    mkdir -p "$home/mods/ViewpointVisualFixes/42/media/java" "$home/mods/RVFCompat/common"
    cp "$WORK/fixture/fixture.jar" "$home/mods/ViewpointVisualFixes/42/media/java/"
    mkdir -p "$home/mods/RVFCompat/42/media/java"
    cp "$COMPAT/mod.info" "$home/mods/RVFCompat/42/"
    cp "$JAR" "$home/mods/RVFCompat/42/media/java/RVFCompat.jar"
    { echo 'VERSION = 1,'; echo 'mods {'; echo "$5" | tr , '\n' | sed 's/.*/    mod = &,/'; echo '}'; echo 'maps {'; echo '}'; } > "$home/mods/default.txt"
    echo "== $1"
    if (cd "$WORK/run" && "${BIN}java" -javaagent:"$ZB"=policy=allow-all,config_dir="$home/zb" -Djava.awt.headless=true \
        -cp "$WORK/test:$GAME" StartTest "$home" "$2" "$6") > "$home.log" 2>&1; then :; else failed=1; fi
    grep -E '^(ok  |FAIL)|^\[RVFCompat\]|^Exception' "$home.log" || { tail -20 "$home.log"; failed=1; }
}
ALL=ZombieBuddy,First,Viewpoint,ViewpointVisualFixes,Last,RVFCompat
CUT=ZombieBuddy,First,Viewpoint,Last,RVFCompat
try "game start with the add-on on the list" default 42.22 Viewpoint $ALL $ALL
try "the add-on is not on the list" default 42.22 Viewpoint $CUT $CUT
try "something it needs is not installed" default 42.22 Missing $ALL $CUT
try "it stops at an older game" default 42.20 Viewpoint $ALL $CUT
try "it allows this game itself" default 42.99 Viewpoint $ALL $ALL
try "the one before it is not installed" default 42.22 Viewpoint ZombieBuddy,First,Viewpoint,Gone,ViewpointVisualFixes,Last,RVFCompat $ALL
try "hosted server" server 42.22 Viewpoint $ALL $ALL
[ $failed = 0 ] && echo "Start check: all passed"
exit $failed
