#!/bin/sh
# The whole host on a ULPI PHY model, as the driver (lib/usb_host_driver.ex) drives it (tb_host_bench.v):
#   ELIXIR_HLS=<elixir-hls checkout> CIRCT_BIN=<CIRCT bin directory> sh test/bench/run.sh
# Builds the package EHLS.USBHost (lib/, compiled by elixir-hls, its circuits made Verilog by CIRCT) as a SoC without a
# CPU (gen_bench.py), runs the steps (iverilog 12, about 3 minutes) and compares what it read and what the device saw
# with expected.log. Needs Python with LiteX. (The hand-written host it replaced, checked against the same file, is at
# the tag python-reference.)
set -e
: "${ELIXIR_HLS:?Set ELIXIR_HLS to an elixir-hls checkout}"
: "${CIRCT_BIN:?Set CIRCT_BIN to the CIRCT bin directory}"
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
ELIXIR_HLS=$(cd "$ELIXIR_HLS" && pwd)
T=$(mktemp -d)
trap 'rm -rf $T' EXIT

# the package: its modules compiled, the circuits' manifest, their Verilog
(cd "$ELIXIR_HLS" && mix compile >/dev/null)
EBIN="$ELIXIR_HLS/_build/dev/lib/elixir_hls/ebin"
mkdir -p "$T/ebin" "$T/hw"
(cd "$ROOT" && EHLS_OUT_DIR="$T/hw" EHLS_SOC=litex elixirc -o "$T/ebin" -pa "$EBIN" lib/*.ex)
python3 "$ELIXIR_HLS/priv/gen_manifest.py" "$T/hw" >/dev/null
for f in "$T"/hw/*.comb.mlir; do
  bash "$ELIXIR_HLS/priv/compile_comb.sh" "$f" "${f%.mlir}.sv"
done

PYTHONPATH="$ELIXIR_HLS/priv/backend/litex${PYTHONPATH:+:$PYTHONPATH}" \
  python3 "$HERE/gen_bench.py" "$T/pkg" "$T/hw" >/dev/null 2>&1 || { echo "gen_bench.py failed"; exit 1; }

iverilog -g2012 -I "$T/pkg" -o "$T/pkg/bench.vvp" "$HERE/tb_host_bench.v" "$HERE/ulpi_phy_model.v" \
  "$T/pkg/top.v" $(cat "$T/pkg/sources.txt") 2>&1 | grep -v -E "Padding|expects 16 bits, got 13" || true
(cd "$T/pkg" && vvp -n bench.vvp +log=bench.log >/dev/null)
if diff "$HERE/expected.log" "$T/pkg/bench.log" >"$T/pkg.diff"; then
  echo "PASS: the steps and the bus as expected.log"
else
  echo "FAIL:"; cat "$T/pkg.diff"; exit 1
fi
