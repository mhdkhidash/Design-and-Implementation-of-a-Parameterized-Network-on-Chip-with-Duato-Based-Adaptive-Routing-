#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
for test in "$@"; do
  "${VERILATOR:-verilator}" --binary --timing --assert -Wno-fatal -Wno-TIMESCALEMOD -j 6 -MAKEFLAGS OPT_FAST=-O0 -f rtl_only.f demo.sv "sim/$test.sv" --top-module "$test" --Mdir "/tmp/noc_${test}_$$"
  "/tmp/noc_${test}_$$/V$test"
done
