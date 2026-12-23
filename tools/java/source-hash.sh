#!/bin/sh
# One fingerprint for every .java file under a source folder: path inside that folder and content, in a fixed order.
set -eu
export LC_ALL=C
cd "$1"
find . -name '*.java' | sort | while read -r f; do printf '%s\n' "$f"; cat "$f"; done | sha256sum | cut -d' ' -f1
