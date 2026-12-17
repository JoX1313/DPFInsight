#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for t in Tests/*.c; do
 gcc -std=c11 -Wall -Wextra -Werror -fsanitize=undefined,address -no-pie Transport/*.c "$t" -lm -o "$tmp/check"
 ASAN_OPTIONS=detect_leaks=0 "$tmp/check"
done
