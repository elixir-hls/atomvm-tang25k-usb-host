#!/bin/sh
# Generates gateware/rtl/usb/<name>_ehls.v from gateware/ehls/<name>.ex (its ports in <name>_ports.ex, its steps in
# lib/usb_host/<name>.ex when the package's circuits use them too):
#   ELIXIR_HLS=<elixir-hls checkout> CIRCT_BIN=<CIRCT bin directory> sh gateware/ehls/gen_ehls.sh <name>...
# with <name> a module of gateware/ehls (usb_sof, usb_bufs, ...). elixir-hls compiles the module (its wiring
# and its combinational circuit as MLIR), CIRCT makes the circuit Verilog, gen_ehls.py the module around it.
# Needs Python with LiteX (migen) as for a build.
set -e
: "${ELIXIR_HLS:?Set ELIXIR_HLS to an elixir-hls checkout}"
: "${CIRCT_BIN:?Set CIRCT_BIN to the CIRCT bin directory}"
[ $# -gt 0 ] || { echo "usage: gen_ehls.sh <name>..."; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
ELIXIR_HLS=$(cd "$ELIXIR_HLS" && pwd)
(cd "$ELIXIR_HLS" && mix compile >/dev/null)
EBIN="$ELIXIR_HLS/_build/dev/lib/elixir_hls/ebin"

for NAME in "$@"; do
  T=$(mktemp -d)
  mkdir -p "$T/ebin"
  # the block's steps (lib/usb_host/<name>.ex, compiled with the package too), when they are kept apart
  STEPS="$HERE/../../lib/usb_host/$NAME.ex"
  # (a block's module places it in the package too: the package's module with it)
  [ ! -f "$STEPS" ] || elixirc -o "$T/ebin" -pa "$EBIN" "$HERE/../../lib/hls_usb_host.ex" "$STEPS"
  elixirc -o "$T/ebin" -pa "$EBIN" "$HERE/${NAME}_ports.ex"
  EHLS_OUT_DIR="$T/out" elixirc -o "$T/ebin" -pa "$T/ebin" -pa "$EBIN" "$HERE/$NAME.ex"
  # the ports module: the one compiled from <name>_ports.ex (it has ports/0 and gateware/0)
  elixir -pa "$T/ebin" -pa "$EBIN" -e '
    [dir] = System.argv()
    [m] = for f <- Path.wildcard(Path.join(dir, "*.Ports.beam")), do: f |> Path.basename(".beam") |> String.to_atom()
    ports = m.ports()
    memories = if function_exported?(m, :memories, 0), do: m.memories(), else: %{}
    IO.puts(JSON.encode!(%{gateware: m.gateware(), inputs: Map.new(ports[:inputs]), outputs: Map.new(ports[:outputs]),
                           memories: memories}))' \
    "$T/ebin" > "$T/ports.json"
  for f in "$T"/out/*.comb.mlir; do
    bash "$ELIXIR_HLS/priv/compile_comb.sh" "$f" "${f%.mlir}.sv"
  done
  PYTHONPATH="$ELIXIR_HLS/priv/backend/litex${PYTHONPATH:+:$PYTHONPATH}" \
    python3 "$HERE/gen_ehls.py" "$T/out" "$T/ports.json" "$NAME" "$HERE/../rtl/usb/${NAME}_ehls.v"
  rm -rf "$T"
  echo "gateware/rtl/usb/${NAME}_ehls.v"
done
