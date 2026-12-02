#!/bin/sh
# Full grid for the intro-night balance experiment. Same seeds for every variant.
# newcomer: 200 nights (seeds 1-200), expert: 300 nights (seeds 1-300).
# Output: one JSON line per cell in ${OUT:-/tmp/balance_exp.jsonl}; then tools/balance_exp/report.py.
set -e
cd "$(dirname "$0")/../.."
python3 tools/balance_exp/make_variants.py >/dev/null
OUT=${OUT:-/tmp/balance_exp.jsonl}
: > "$OUT"
for nights in gentle half normal deeper; do
  for variant in ${VARIANTS:-live base turnoil warn both oil10 oil15 bottles cleaver}; do
    godot --headless --path . --script tools/balance_exp/run.gd -- $variant newcomer $nights 200 1 2>&1 | sed -n 's/^EXP //p' >> "$OUT" &
    godot --headless --path . --script tools/balance_exp/run.gd -- $variant expert $nights 300 1 2>&1 | sed -n 's/^EXP //p' >> "$OUT" &
    wait
  done
done
echo "cells: $(wc -l < "$OUT")"
