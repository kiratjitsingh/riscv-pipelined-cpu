#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p results/synthesis

for mode in 0 1; do

    if [ "$mode" -eq 0 ]; then
        name="baseline"
    else
        name="forwarding"
    fi

    yosys -Q -T -p "
        read_liberty -lib technology/Nangate45.lib
        read_verilog -sv rtl/*.sv

        chparam -set ENABLE_FORWARDING $mode pipeline_core

        synth -top pipeline_core -flatten -noabc

        dfflibmap -liberty technology/Nangate45.lib
        abc -liberty technology/Nangate45.lib

        clean
        check

        stat -liberty technology/Nangate45.lib

        write_verilog -noattr -noexpr -nodec \
            results/synthesis/$name.v
    " > results/synthesis/$name.log

    echo "===== $name ====="

    grep -Ei 'chip area|number of cells|sequential elements' \
        results/synthesis/$name.log | tail -n 8

done

echo "Synthesis complete."
