#!/bin/sh
# The soft PHY of this checkout against the hand-written one of the tag v0.3.0, on the same line and link
# (tb_softphy_compare.v, Icarus 12; the Gowin primitives and PLLs from prims_sim.v):
#   sh test/softphy/run.sh [SEEDS] [HS_US] [FS_US]      (defaults 4 400 200; a few minutes a seed; the seeds go
#   through the dividers' start-up skews: none, clk60 2 ns ahead, 2 ns behind)
# The PHY circuits of this checkout (EHLS.USBHost.SoftFront / SoftLine) are written with mix ehls.verilog
# --instance in a scratch project with phy: "soft" (elixir_hls from ELIXIR_HLS=<path> when set, else Hex), or
# taken from EHLS_VERILOG=<dir> (softphy_*.v of an earlier run); softphy_gen_top.v connects them.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
SEEDS=${1:-4}; HS=${2:-400}; FS=${3:-200}
[ "$SEEDS" -ge 1 ] || { echo "run.sh: no seeds"; exit 1; }
if [ -n "$SOFTPHY_OUT" ]; then T=$SOFTPHY_OUT; mkdir -p "$T"; else T=$(mktemp -d); trap 'rm -rf $T' EXIT; fi

# the reference: the tag's soft PHY, its modules and package renamed orig_*
REF=v0.3.0
NAMES='softphy_utmi usb_phy_gowin_sl UsbCdr OsCdr BitGearbox UsbPhy UsbPhyRx UsbPhyTx usb_pkg'
RE=$(echo $NAMES | sed 's/ /\\|/g')
for f in usb_pkg.sv usb_phy_rx.sv usb_phy_tx.sv usb_phy.sv bit_gearbox.sv usb_cdr.v usb_phy_gowin_sl.v softphy_utmi.v; do
  git -C "$ROOT" show "$REF:gateware/rtl/softphy/$f" \
    | sed -e "s/\\b\\($RE\\)\\b/orig_\\1/g" > "$T/orig_$f"
done
# iverilog 12 coerces `input var logic` ports driven by another module to inout and does not take `case ... inside`
fix() { sed -E -e 's/input( +)var logic/input\1logic/' -e 's/case \((.*)\) inside/case (\1)/' "$1" > "$T/fix.tmp"
        mv "$T/fix.tmp" "$T/$(basename "$1")"; }
for f in "$T"/orig_*.sv; do fix "$f"; done
INSTANCES='softphy_squelch softphy_cdr softphy_gearbox softphy_se0 softphy_rxbuf softphy_serializer softphy_line'
if [ -z "$EHLS_VERILOG" ]; then
  EHLS_VERILOG=$T/gen/out/verilog
  mkdir -p "$T/gen/config"
  if [ -n "$ELIXIR_HLS" ]; then DEP="path: \"$ELIXIR_HLS\""; else DEP='"~> 0.3.0"'; fi
  cat > "$T/gen/mix.exs" <<MIX
defmodule SoftphyGen.MixProject do
  use Mix.Project
  def project, do: [app: :softphy_gen, version: "0.1.0", deps: [{:elixir_hls, $DEP}]]
end
MIX
  echo 'import Config
config :elixir_hls, block_options: [{EHLS.USBHost, phy: "soft"}]' > "$T/gen/config/config.exs"
  (cd "$T/gen" && mix deps.get > /dev/null &&
   for i in $INSTANCES; do
     mix ehls.verilog --instance $i --out out "$ROOT"/lib/*.ex > "$T/gen/$i.log" 2>&1 || { tail -n 20 "$T/gen/$i.log"; exit 1; }
   done)
fi
NEW="$HERE/softphy_gen_top.v"
for i in $INSTANCES; do NEW="$NEW $EHLS_VERILOG/$i.v"; done
for f in $(sed -n 's/^ *\(.*\.s\?v\) *$/\1/p' "$HERE/sources.txt"); do
  case "$f" in pll_*) continue;; esac
  case "$f" in *.sv) fix "$ROOT/gateware/rtl/softphy/$f"; NEW="$NEW $T/$f";; *) NEW="$NEW $ROOT/gateware/rtl/softphy/$f";; esac
done

rm -f "$T/cmp.vvp"
iverilog -g2012 -o "$T/cmp.vvp" -s tb "$HERE/tb_softphy_compare.v" "$HERE/prims_sim.v" \
  "$T/orig_usb_pkg.sv" "$T/orig_usb_phy_rx.sv" "$T/orig_usb_phy_tx.sv" "$T/orig_usb_phy.sv" "$T/orig_bit_gearbox.sv" \
  "$T/orig_usb_cdr.v" "$T/orig_usb_phy_gowin_sl.v" "$T/orig_softphy_utmi.v" $NEW > "$T/iverilog.log" 2>&1 \
  || { cat "$T/iverilog.log"; echo "run.sh: iverilog failed"; exit 1; }
grep -v -E 'sorry: constant selects|coerced to inout|no sensitivities|Padding' "$T/iverilog.log" || true

status=0
s=1
while [ $s -le "$SEEDS" ]; do
  # the dividers' start-up skew, by seed: none, clk60 2 ns ahead of pclk, 2 ns behind (up to 2.1 ns on the device)
  case $((s % 3)) in 1) SKEW="";; 2) SKEW="+clk60_lead_ps=2000";; 0) SKEW="+clk60_lag_ps=2000";; esac
  echo "seed $s ${SKEW:-(no skew)}"
  vvp -n "$T/cmp.vvp" +seed=$s +hs_us=$HS +fs_us=$FS $SKEW $SOFTPHY_ARGS > "$T/s$s.out" || status=1
  grep -v -e finish -e "^  [0-9]* us:" "$T/s$s.out" | tail -n 12
  tail -n 2 "$T/s$s.out" | grep -q '^PASS' || status=1
  s=$((s + 1))
done
[ $status = 0 ] && echo "ALL PASS" || { echo "FAILED"; exit 1; }
