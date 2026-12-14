#!/bin/sh
cd "$(dirname "$0")/../.." || exit 1
failed=0
echo "== luac5.1 -p on every .lua under installer/"
find installer -name '*.lua' -exec luac5.1 -p {} + || failed=1
for test in tools/lua-tests/*_test.lua; do
    echo "== $test"
    lua5.1 "$test" || failed=1
done
[ "$failed" -eq 0 ] && echo "Lua tests: all passed" || echo "Lua tests: FAILED"
exit "$failed"
