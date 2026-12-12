# The soft USB 2.0 HS PHY

A USB 2.0 high-speed PHY in the FPGA (no PHY chip): the pins, a few resistors and two LVDS
comparators; 4x oversampling with IDES16 / OSER16 at 960 MHz. Not used by the package
now (its placement in elixir-hls is #21); the Python host at the tag `python-reference` placed it
(gateware/softphy.py) through the UTMI (utmi_host_link.v).

From [ciniml/fpga_samples](https://github.com/ciniml/fpga_samples) (commit abbbde4), Boost Software
License 1.0 (LICENSE_1_0.txt in this directory), by Kenta Ida, with changes marked in each file:

- `usb_pkg.sv`, `usb_phy.sv`, `usb_phy_rx.sv`, `usb_phy_tx.sv`, `bit_gearbox.sv`: rtl/usb, rtl/oscdr
  (Veryl 0.22.1 output). `usb_phy_tx.sv` is a smaller rewrite with the same ports and the same line
  output; `usb_phy_rx.sv` / `usb_phy.sv` have the parameter `SE0_WORD`.
- `usb_phy_gowin_sl.v`: the Gowin wrapper, with `CMP_DN_INV`, `SE0_REG` and `LITE`.
- `pll_hs960.v`: eda/usb_device/src/tangprimer25k/pll_hs960.

Written for this package (Apache-2.0): `usb_cdr.v` (UsbCdr, the clock/data recovery in place of the
author's OsCdr), `pll_usb60.v` (the 60 MHz PLL, the settings of the author's pll_usb),
`softphy_utmi.v`.
