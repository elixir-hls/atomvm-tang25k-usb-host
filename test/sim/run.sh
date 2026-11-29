#!/bin/sh
# The host's simulations (iverilog 12): sh test/sim/run.sh
#   tb_utmi_regs.v : utmi_host_link's registers
#   tb_host_utmi.sv: utmi_host_link on UsbPhy against UsbDevice on UsbPhy, attach to GET_DESCRIPTOR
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
# the status: both printed PASS as their last word
tail -n 2 $T/regs.out | grep -q '^PASS' && tail -n 2 $T/host.out | grep -q '^PASS' || { echo "FAILED"; exit 1; }
