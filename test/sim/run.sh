#!/bin/sh
# The host's simulations (iverilog 12): sh test/sim/run.sh
#   tb_utmi_regs.v : utmi_host_link's registers
#   tb_host_utmi.sv: utmi_host_link on UsbPhy against UsbDevice on UsbPhy, attach to GET_DESCRIPTOR
#   tb_ulpi_link_compare.v: ulpi_link.v and ulpi_link_ehls.v (from gateware/ehls/ulpi_link.ex) on the same
#                     random bus traffic, every output in every cycle (about a minute)
#   tb_usb_<block>_compare.v: usb_<block>.v and usb_<block>_ehls.v (from gateware/ehls/usb_<block>.ex), the
#                     same way, for sof, tx_mux, hs_chirp, xact_arb, xact, bulk_in and bufs (bufs on two
#                     clocks, the CPU side as usb_bufs.v has it) (about a minute)
# iverilog 12 coerces `input var logic` ports driven by another module to inout (two drivers) and does not
# take `case ... inside`, so the SystemVerilog sources are compiled from a temporary copy without them.
set -e
cd "$(dirname "$0")"
R=../../gateware/rtl
T=$(mktemp -d)
trap 'rm -rf $T' EXIT
iverilog -g2012 -o $T/regs.vvp tb_utmi_regs.v $R/usb/utmi_host_link.v
vvp -n $T/regs.vvp > $T/regs.out; grep -v finish $T/regs.out
for f in $R/softphy/usb_pkg.sv $R/softphy/usb_phy_rx.sv $R/softphy/usb_phy_tx.sv $R/softphy/usb_phy.sv \
         usb_descriptor_rom.sv usb_sie.sv usb_device.sv; do
  sed -E -e 's/input( +)var logic/input\1logic/' -e 's/case \((.*)\) inside/case (\1)/' $f > $T/$(basename $f)
done
iverilog -g2012 -o $T/host.vvp -s tb_host_utmi tb_host_utmi.sv $T/usb_pkg.sv $T/usb_phy_rx.sv $T/usb_phy_tx.sv \
  $T/usb_phy.sv $T/usb_descriptor_rom.sv $T/usb_sie.sv $T/usb_device.sv $R/usb/utmi_host_link.v 2>&1 \
  | grep -v -E 'sorry: constant selects|coerced to inout|no sensitivities' || true
vvp -n $T/host.vvp > $T/host.out; grep -v finish $T/host.out
iverilog -g2012 -o $T/cmp.vvp tb_ulpi_link_compare.v $R/usb/ulpi_link.v $R/usb/ulpi_link_ehls.v
vvp -n $T/cmp.vvp > $T/cmp.out; grep -v finish $T/cmp.out
for b in sof tx_mux hs_chirp xact_arb xact bulk_in bufs; do
  iverilog -g2012 -o $T/$b.vvp tb_usb_${b}_compare.v $R/usb/usb_$b.v $R/usb/usb_${b}_ehls.v
  vvp -n $T/$b.vvp > $T/$b.out; grep -v finish $T/$b.out
done
# the status: all printed PASS as their last word
for o in regs host cmp sof tx_mux hs_chirp xact_arb xact bulk_in bufs; do
  tail -n 2 $T/$o.out | grep -q '^PASS' || { echo "FAILED ($o)"; exit 1; }
done
