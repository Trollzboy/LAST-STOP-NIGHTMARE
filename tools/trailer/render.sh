#!/bin/bash
# Draws every frame that a cut needs, and only what is not there yet: it can be stopped and started again.
#   PY=python-with-bpy GRADE=python-with-OpenEXR tools/trailer/render.sh WORK [jobs]
# WORK is described in stage.py. Pictures go to WORK/raw and WORK/graded. Fast shots are drawn smaller: they are blurred.
cd "$(dirname "$0")/../.." || exit 1
work=$1 jobs=${2:-3}
export PY work THREADS=${THREADS:-2}
python3 - <<P | xargs -P "$jobs" -L 1 bash -c '$PY tools/trailer/stage.py $work $work/raw $0 --frames $1 --samples $2 --scale $3 > $work/raw/$0-$1.log 2>&1 || echo "failed: $0 $1"'
import sys
sys.path.insert(0, "tools/trailer")
import edit
for shot, (a, b) in sorted(edit.needed().items(), key=lambda x: x[0] not in ("face", "back", "vacancy")):
    fast = shot in ("run", "behind", "carrier", "dash", "hide", "face")
    parts = max(1, round((b - a) / 30))
    for i in range(parts):
        print(shot, f"{a + (b - a) * i // parts}-{a + (b - a) * (i + 1) // parts}", 8, "0.5625" if fast else "0.6666667")
P
$GRADE tools/trailer/grade.py "$work/raw" "$work/graded" $(python3 -c 'import sys; sys.path.insert(0, "tools/trailer"); import edit; print(*edit.needed())') | tail -1
