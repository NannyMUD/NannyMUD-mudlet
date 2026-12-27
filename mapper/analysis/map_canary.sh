#!/bin/sh
# Lays out the invented maps (make_maps.lua) and prints one line of counts for each.
# The gate compares it with analysis/maps/expected.out; a difference means a layout moved.
#
#   usage: map_canary.sh [outfile]     without one, the baseline itself is rewritten
cd "$(dirname "$0")/.." || exit 1
out="${1:-analysis/maps/expected.out}"
: > "$out" || exit 1
for f in analysis/maps/*.txt; do
  line=$(luajit analysis/test_dump_layout.lua "$f" 2>&1 | tail -1 | tr -d '\r' | sed 's/^[^ ]*  *[0-9.]*s  *//')
  printf '%-8s %s\n' "$(basename "$f" .txt)" "$line" >> "$out"
done
