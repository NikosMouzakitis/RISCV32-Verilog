#!/usr/bin/env bash
# visualize.sh — generate an SVG schematic of a Verilog module using Yosys + netlistsvg.
# The output SVG gets a solid white background.
#
# Usage:
#   ./visualize.sh                     # defaults: top = riscv_core, all *.v in folder
#   ./visualize.sh alu                 # visualize just the alu module
#   ./visualize.sh riscv_core          # visualize the whole core
#   ./visualize.sh alu --flatten       # flatten to basic gates instead of showing submodules
#
# Output: <module>.svg  (open it in a browser)

set -e

# ---- config ----
TOP="${1:-riscv_core}"
FLATTEN=""
[ "$2" == "--flatten" ] && FLATTEN="flatten;"

# Collect synthesizable sources: every .v EXCEPT testbenches (tb_*.v)
SRCS=$(ls *.v | grep -v '^tb_' | tr '\n' ' ')

echo "Top module : $TOP"
echo "Sources    : $SRCS"
echo "Flatten    : ${FLATTEN:-no}"
echo

# ---- 1. check tools ----
if ! command -v yosys >/dev/null; then
    echo "ERROR: yosys not found. Install with:  sudo apt install yosys"
    exit 1
fi
if ! command -v netlistsvg >/dev/null; then
    echo "netlistsvg not found. Installing via npm..."
    npm install -g netlistsvg || sudo npm install -g netlistsvg || {
        echo "ERROR: could not install netlistsvg."
        exit 1
    }
fi

# ---- 2. Yosys: read + prep + emit JSON netlist ----
echo "[1/3] Running Yosys..."
yosys -p "read_verilog -sv $SRCS; hierarchy -top $TOP; ${FLATTEN} prep -top $TOP; write_json ${TOP}.json" \
    | grep -Ei 'warning|latch|error' || true

# ---- 3. netlistsvg: JSON -> SVG ----
echo "[2/3] Running netlistsvg..."
netlistsvg "${TOP}.json" -o "${TOP}.svg"

# ---- 4. add a white background rectangle ----
echo "[3/3] Adding white background..."
W=$(grep -oP 'width="\K[0-9.]+' "${TOP}.svg" | head -1)
H=$(grep -oP 'height="\K[0-9.]+' "${TOP}.svg" | head -1)
sed -i "0,/<svg[^>]*>/s//&\n  <rect x=\"0\" y=\"0\" width=\"${W}\" height=\"${H}\" fill=\"white\"\/>/" "${TOP}.svg"

echo
echo "Done -> ${TOP}.svg  (white background, ${W}x${H})"
echo "Open it with:  xdg-open ${TOP}.svg   (or just open it in your browser)"
