# The soft USB 2.0 HS PHY

A USB 2.0 high-speed PHY in the FPGA (no PHY chip): the pins, a few resistors and two LVDS
comparators; 4x oversampling with IDES16 / OSER16 at 960 MHz. The package places it with
`phy: "soft"`. This directory holds what needs Gowin's primitives; the PHY's logic is the package's,
in elixir-hls:

    link (clk60, EHLS.USBHost.UTMILink) --UTMI--> line coding (clk60, EHLS.USBHost.SoftLine)
      <--> front end (120 MHz pclk, EHLS.USBHost.SoftFront) <--> softphy_io <--> the pins

- `softphy_io.v`: the primitives (DHCE, CLKDIV, IDES16, OSER16, the LVDS buffers), the clocks'
  start-up order and `ph`. From [ciniml/fpga_samples](https://github.com/ciniml/fpga_samples)
  (commit abbbde4), rtl/usb/gowin/usb_phy_gowin_sl.v, by Kenta Ida, Boost Software License 1.0
  (LICENSE_1_0.txt in this directory).
- `pll_hs960.v`: from the same repository, eda/usb_device/src/tangprimer25k/pll_hs960, Boost Software
  License 1.0.
- `pll_usb60.v` (the 60 MHz PLL, the settings of the author's pll_usb) and `softphy_utmi.v` (the
  PLLs, the resets and softphy_io): written for this package, Apache-2.0.

`lib/soft_front.ex` and `lib/soft_line.ex` follow the author's UsbPhy and usb_phy_gowin_sl and this
package's UsbCdr cycle for cycle (the hand-written Verilog is at the tag v0.3.0); `test/softphy/run.sh`
compares the two at the pins and the UTMI.
