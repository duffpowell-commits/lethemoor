#!/bin/sh
# Full grid. Same seeds for every variant: newcomer 1-200, expert 1-300.
# Output: one JSON line per cell in ${OUT:-/tmp/balance_fb.jsonl}; then tools/balance_fb/report.py.
set -e
cd "$(dirname "$0")/../.."
python3 tools/balance_fb/make_variants.py >/dev/null
OUT=${OUT:-/tmp/balance_fb.jsonl}
: > "$OUT"
J=${J:-$(nproc)}
for nights in gentle half normal deeper; do
  for variant in ${VARIANTS:-base old turnfree hook caches live start75}; do
    echo "$variant newcomer $nights 200"
    echo "$variant expert $nights 300"
  done
done | xargs -P "$J" -L 1 sh -c 'godot --headless --path . --script tools/balance_fb/run.gd -- $0 $1 $2 $3 1 2>&1 | sed -n "s/^EXP //p" >> "'"$OUT"'"'
echo "cells: $(wc -l < "$OUT")"
