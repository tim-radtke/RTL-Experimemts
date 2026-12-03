#!/usr/bin/env bash
# Run a practice problem's testbench.
#
#   ./run.sh p1                 your RTL in p1_*/, Icarus Verilog
#   ./run.sh p1 --verilator     your RTL, Verilator (stricter lint, faster)
#   ./run.sh p1 --solution      the reference solution (spoiler!)
#   ./run.sh all [--solution]   every problem
#
# macOS setup:  brew install icarus-verilog verilator
# Waveforms:    each run writes pN.vcd in build/; open with Surfer or GTKWave
#               (brew install surfer)
set -euo pipefail
cd "$(dirname "$0")"

SIM=icarus
USE_SOLUTION=0
TARGETS=()
for arg in "$@"; do
  case "$arg" in
    --verilator) SIM=verilator ;;
    --solution)  USE_SOLUTION=1 ;;
    all)         TARGETS+=(p1 p2 p3 p4 p5 p6) ;;
    p[1-6])      TARGETS+=("$arg") ;;
    *) echo "unknown argument: $arg"; sed -n '2,11p' "$0"; exit 2 ;;
  esac
done
[ ${#TARGETS[@]} -eq 0 ] && { sed -n '2,11p' "$0"; exit 2; }

run_one() {
  local p=$1
  local dir; dir=$(ls -d ${p}_*/ | head -1); dir=${dir%/}
  local tb; tb=$(ls "$dir"/tb_*.sv)
  local top; top=$(basename "$tb" .sv)
  local rtl

  if [ $USE_SOLUTION -eq 1 ]; then 
    rtl=$(ls "$dir"/solution/*.sv); 
  else 
    rtl=$(ls "$dir"/*.sv | grep -v '/tb_'); 
  fi

  mkdir -p build/$p
  echo "=== $p ($dir) with $SIM $( [ $USE_SOLUTION -eq 1 ] && echo '[reference solution]') ==="
  
  if [ $SIM = icarus ]; then
    iverilog -g2012 -Wall -Wno-timescale -Wno-implicit-dimensions -o build/$p/sim -s "$top" $rtl "$tb"
    (cd build/$p && vvp -n sim)
  else
    # 1) strict lint of the design only (this is the feedback worth reading)
    echo "--- verilator -Wall lint of $(basename $rtl) ---"
    verilator --lint-only -Wall -Wno-fatal -Wno-DECLFILENAME $rtl 2>&1 | grep -E '^%(Warning|Error)' || echo "lint clean"
    # 2) build + run the testbench (testbench warnings suppressed)
    verilator --binary --timing -j 0 -Wno-fatal -Wno-lint -Wno-style \
      --top-module "$top" -Mdir build/$p/obj $rtl "$tb" >build/$p/verilator.log 2>&1 \
      || { grep -E '%Error' build/$p/verilator.log | head -20; return 1; }
    (cd build/$p && ./obj/V"$top" | grep -v 'dumpvar ignored')
  fi
}

for t in "${TARGETS[@]}"; do run_one "$t"; done
