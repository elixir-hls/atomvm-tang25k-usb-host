#!/bin/sh
# Generates gateware/rtl/usb/<name>_ehls.v from gateware/ehls/<name>.ex (its ports in <name>_ports.ex, the steps it
# places in lib/), with elixir-hls' mix ehls.verilog, from the package's own Mix project:
#   CIRCT_BIN=<CIRCT bin directory> sh gateware/ehls/gen_ehls.sh <name>...
# with <name> a module of gateware/ehls (usb_sof, usb_bufs, ...): the instance <name> of its module ...Compare as the
# module <name>_ehls, with the ports of <name>.v (test/sim/run.sh compares the two cycle by cycle). Needs what
# mix ehls.verilog needs (CIRCT, python3 with LiteX); ELIXIR_HLS=<elixir-hls checkout> (elixir_hls 0.1.0 has no
# mix ehls.verilog: a checkout until the next release).
set -e
: "${CIRCT_BIN:?Set CIRCT_BIN to the CIRCT bin directory}"
[ $# -gt 0 ] || { echo "usage: gen_ehls.sh <name>..."; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
cd "$ROOT"
WITH=$(for f in lib/*.ex; do printf -- "--with %s " "$f"; done)
mix deps.get >/dev/null

for NAME in "$@"; do
  T=$(mktemp -d)
  # shellcheck disable=SC2086
  mix ehls.verilog --instance "Compare.$NAME" --module "${NAME}_ehls" --out "$T" $WITH \
    --with "gateware/ehls/${NAME}_ports.ex" "gateware/ehls/$NAME.ex" >"$T/mix.log" 2>&1 \
    || { cat "$T/mix.log"; echo "mix ehls.verilog --instance Compare.$NAME failed"; rm -rf "$T"; exit 1; }
  cp "$T/verilog/${NAME}_ehls.v" "gateware/rtl/usb/${NAME}_ehls.v"
  rm -rf "$T"
  echo "gateware/rtl/usb/${NAME}_ehls.v"
done
