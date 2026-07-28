#!/usr/bin/env bash
# visualize.sh — generate an SVG schematic of a Verilog module using Yosys + netlistsvg.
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
TOP="${1:-riscv_core}"          # module to visualize (default: riscv_core)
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
    echo "netlistsvg not found. Installing locally via npm..."
    npm install -g netlistsvg || {
        echo "ERROR: could not install netlistsvg. Try:  sudo npm install -g netlistsvg"
        exit 1
    }
fi

# ---- 2. Yosys: read + prep + emit JSON netlist ----
echo "[1/2] Running Yosys..."
yosys -p "read_verilog -sv $SRCS; hierarchy -top $TOP; ${FLATTEN} prep -top $TOP; write_json ${TOP}.json" \
    | grep -Ei 'warning|latch|error' || true

# ---- 3. netlistsvg: JSON -> SVG ----
echo "[2/2] Running netlistsvg..."
netlistsvg "${TOP}.json" -o "${TOP}.svg"

echo
echo "Done -> ${TOP}.svg"
echo "Open it with:  xdg-open ${TOP}.svg   (or just open it in your browser)"
