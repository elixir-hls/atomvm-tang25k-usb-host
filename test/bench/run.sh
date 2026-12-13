#!/bin/sh
# The whole host on a ULPI PHY model, as the driver (lib/usb_host_driver.ex) drives it (tb_host_bench.v):
#   ELIXIR_HLS=<elixir-hls checkout> CIRCT_BIN=<CIRCT bin directory> sh test/bench/run.sh
# Builds the package EHLS.USBHost (lib/) as a SoC without a CPU with elixir-hls' mix ehls.verilog --soc, from the
# package's own Mix project (ELIXIR_HLS: elixir_hls 0.1.0 has no --soc, so a checkout until the next release), its system clock nominally
# 100 kHz so that a "second" (ulpi_freq) is 100000 clocks, 2 ms of the testbench's 50 MHz. Then runs the steps
# (iverilog 12, about 3 minutes) and compares what it read and what the device saw with expected.log. Needs what
# mix ehls.verilog needs (CIRCT, python3 with LiteX). (The hand-written host it replaced, checked against the same
# file, is at the tag python-reference.)
set -e
: "${CIRCT_BIN:?Set CIRCT_BIN to the CIRCT bin directory}"
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf $T' EXIT

(cd "$ROOT" && mix deps.get && mix ehls.verilog --soc --sys-clk-hz 100000 --out "$T" lib/*.ex) >"$T/mix.log" 2>&1 \
  || { cat "$T/mix.log"; echo "mix ehls.verilog --soc failed"; exit 1; }
V="$T/verilog"

iverilog -g2012 -I "$V" -o "$V/bench.vvp" "$HERE/tb_host_bench.v" "$HERE/ulpi_phy_model.v" \
  "$V/top.v" $(cat "$V/sources.txt") 2>&1 | grep -v -E "Padding|expects 16 bits, got 13" || true
(cd "$V" && vvp -n bench.vvp +log=bench.log >/dev/null)
if diff "$HERE/expected.log" "$V/bench.log" >"$T/pkg.diff"; then
  echo "PASS: the steps and the bus as expected.log"
else
  echo "FAIL:"; cat "$T/pkg.diff"; exit 1
fi
