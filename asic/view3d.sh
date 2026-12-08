#!/usr/bin/env bash
# view3d.sh — open a LibreLane GDS in native KLayout and start the 2.5D (3D) view.
#
#   asic/view3d.sh                 # newest run's final GDS (any run)
#   asic/view3d.sh path/to/x.gds   # any GDS, e.g. asic/runs/pipe_p12/final/gds/riscv_core.gds
#   make asic-3d                   # same as the first form
#
# Runs KLayout on the host (not in Docker), because the 3D view needs OpenGL
# and the Docker GUI has no GPU access. Needs KLayout >= 0.28.
#
# In the 3D window: left-drag = rotate, right-drag / wheel = move/zoom,
# the layer list on the right toggles layers (hide met4/met5 to see the cells).
# Tip: the full chip is heavy; zoom the 2D view into a small area first, close
# the 3D window, and run Tools -> "Efabless sky130" -> D25 View again: it
# renders only what is visible.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"

if [[ $# -ge 1 ]]; then
    gds="$1"
else
    # newest final GDS of any run (RUN_* or a TAG= run), by modification time
    gds="$(ls -1t "$here"/runs/*/final/gds/*.gds 2>/dev/null | head -n1 || true)"
    [[ -n "$gds" ]] || { echo "no GDS found under $here/runs — run 'make asic' first" >&2; exit 1; }
fi
[[ -f "$gds" ]] || { echo "not a file: $gds" >&2; exit 1; }

# sky130A install managed by ciel (LibreLane's PDK manager)
pdk="${PDK_ROOT:-$HOME/.ciel}"
kl="$(ls -1d "$pdk"/ciel/sky130/versions/*/sky130A/libs.tech/klayout 2>/dev/null | tail -n1 || true)"
[[ -n "$kl" ]] || { echo "sky130A KLayout tech files not found under $pdk" >&2; exit 1; }

command -v klayout >/dev/null || { echo "klayout not installed (sudo apt install klayout)" >&2; exit 1; }

echo "GDS: $gds"
# view3d.py runs the D25 script, then keeps KLayout open (see the comment there)
exec klayout -l "$kl/tech/sky130A.lyp" "$gds" -rd d25="$kl/d25/sky130.lyd25" -r "$here/view3d.py"
