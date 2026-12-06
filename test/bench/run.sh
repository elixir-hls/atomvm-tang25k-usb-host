#!/bin/sh
# The whole host on a ULPI PHY model, as the driver (lib/usb_host_driver.ex) drives it (tb_host_bench.v):
#   ELIXIR_HLS=<elixir-hls checkout> CIRCT_BIN=<CIRCT bin directory> sh test/bench/run.sh
# Builds two SoCs without a CPU (gen_bench.py): the host of gateware/usbh.py, and the package EHLS.USBHost (lib/,
# compiled by elixir-hls, its circuits made Verilog by CIRCT); runs the same steps on both (iverilog 12, about 3
# minutes each) and compares what each read and what the device saw with expected.log. Needs Python with LiteX.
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

python3 "$HERE/gen_bench.py" ref "$T/ref" >/dev/null 2>&1 || { echo "gen_bench.py ref failed"; exit 1; }
PYTHONPATH="$ELIXIR_HLS/priv/backend/litex${PYTHONPATH:+:$PYTHONPATH}" \
  python3 "$HERE/gen_bench.py" pkg "$T/pkg" "$T/hw" >/dev/null 2>&1 || { echo "gen_bench.py pkg failed"; exit 1; }

status=0
for v in ref pkg; do
  def=""
  [ "$v" = pkg ] && def="-DPKG"
  iverilog -g2012 $def -I "$T/$v" -o "$T/$v/bench.vvp" "$HERE/tb_host_bench.v" "$HERE/ulpi_phy_model.v" \
    "$T/$v/top.v" $(cat "$T/$v/sources.txt") 2>&1 | grep -v -E "Padding|expects 16 bits, got 13" || true
  (cd "$T/$v" && vvp -n bench.vvp +log=bench.log >/dev/null)
  if diff "$HERE/expected.log" "$T/$v/bench.log" >"$T/$v.diff"; then
    echo "PASS $v: the steps and the bus as expected.log"
  else
    echo "FAIL $v:"; cat "$T/$v.diff"; status=1
  fi
done
exit $status
