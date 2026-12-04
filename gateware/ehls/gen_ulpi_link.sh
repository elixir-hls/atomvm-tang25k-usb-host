#!/bin/sh
# Generates gateware/rtl/usb/ulpi_link_ehls.v from gateware/ehls/ulpi_link.ex:
#   ELIXIR_HLS=<elixir-hls checkout> CIRCT_BIN=<CIRCT bin directory> sh gateware/ehls/gen_ulpi_link.sh
# elixir-hls compiles the link (its wiring and its combinational circuit as MLIR), CIRCT makes the
# circuit Verilog, gen_ulpi_link.py the module around it. Needs Python with LiteX (migen) as for a build.
set -e
: "${ELIXIR_HLS:?Set ELIXIR_HLS to an elixir-hls checkout}"
: "${CIRCT_BIN:?Set CIRCT_BIN to the CIRCT bin directory}"
HERE=$(cd "$(dirname "$0")" && pwd)
ELIXIR_HLS=$(cd "$ELIXIR_HLS" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

(cd "$ELIXIR_HLS" && mix compile >/dev/null)
EBIN="$ELIXIR_HLS/_build/dev/lib/elixir_hls/ebin"
mkdir -p "$T/ebin"
elixirc -o "$T/ebin" -pa "$EBIN" "$HERE/ulpi_link_ports.ex"
EHLS_OUT_DIR="$T/out" elixirc -o "$T/ebin" -pa "$T/ebin" -pa "$EBIN" "$HERE/ulpi_link.ex"
elixir -pa "$T/ebin" -pa "$EBIN" -e '
  ports = EHLS.USBHost.ULPILink.Ports.ports()
  IO.puts(JSON.encode!(%{inputs: Map.new(ports[:inputs]), outputs: Map.new(ports[:outputs])}))' > "$T/ports.json"
for f in "$T"/out/*.comb.mlir; do
  bash "$ELIXIR_HLS/priv/compile_comb.sh" "$f" "${f%.mlir}.sv"
done
PYTHONPATH="$ELIXIR_HLS/priv/backend/litex${PYTHONPATH:+:$PYTHONPATH}" \
  python3 "$HERE/gen_ulpi_link.py" "$T/out" "$T/ports.json" "$HERE/../rtl/usb/ulpi_link_ehls.v"
echo "gateware/rtl/usb/ulpi_link_ehls.v"
