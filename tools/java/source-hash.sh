#!/bin/sh
# One fingerprint for every .java file under a source folder: path and content, in a fixed order.
set -eu
export LC_ALL=C
find "$1" -name '*.java' | sort | while read -r f; do printf '%s\n' "$f"; cat "$f"; done | sha256sum | cut -d' ' -f1
