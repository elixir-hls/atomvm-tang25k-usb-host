defmodule EHLS.USBHost do
  @moduledoc """
  USB 2.0 high-speed host for elixir-hls / atomvm-tang25k-hls (`EHLS.Blocks`; FPGA side:
  gateware/hls_usb_host.py), on a USB3300 ULPI PHY or on the soft PHY in the FPGA:

      use EHLS, blocks: [EHLS.USBHost]                           # USB3300 on J4 / J5
      use EHLS, blocks: [{EHLS.USBHost, pins: [stp: "j4:0"]}]   # other pins than the defaults
      use EHLS, blocks: [{EHLS.USBHost, phy: "soft"}]            # the soft PHY on J4, no PHY chip
      use EHLS, blocks: [{EHLS.USBHost, ulpi_link: "ehls"}]      # the USB3300's link written in elixir-hls

  `phy: "soft"` takes Dock J4 (its pins: `dx_p`, `dx_n`, `cmpdp_p`, `cmpdp_n`, `cmpdm_p`, `cmpdm_n`,
  `term_dp`, `term_dn`, FPGA balls; the display keeps J6). The same board works on J6:
  `pins: [dx_p: "F5", dx_n: "G5", cmpdp_p: "G7", cmpdp_n: "G8", term_dp: "H8", term_dn: "H7",
  cmpdm_p: "H5", cmpdm_n: "J5"]`. Its clocks are
  `usbphy_pclk` (120 MHz) and `usbphy_clk60` (60 MHz) in the timing report. The C side and the
  blocks are the same for both PHYs.

  `ulpi_link: "ehls"` (USB3300 only) takes the link generated from gateware/ehls/ulpi_link.ex
  (gateware/rtl/usb/ulpi_link_ehls.v) instead of the hand-written ulpi_link.v; the two are the same
  cycle for cycle from the third cycle after reset (test/sim/run.sh).

    * `usb_bulk_in()`: source, the payload of a continuous bulk IN, one byte per word (a
      device driver, e.g. atomvm-tang25k-rtlsdr, sets up the device and starts the engine);
    * peripheral `:usb_host`: the host for the CPU's transfers alone.

  Supported for now: what atomvm-fm-radio needs. In a pipeline only bulk IN (no blocks for
  bulk OUT, interrupt or isochronous transfers); from the CPU, control transfers and single
  transactions (the C library in src/usb/).
  """
  @behaviour EHLS.Blocks

  @impl true
  def soc, do: :litex

  @impl true
  def blocks, do: %{usb_bulk_in: {:source, 0}}

  @impl true
  def types, do: %{usb_bulk_in: {nil, :u8}}

  @impl true
  def peripherals, do: [:usb_host]

  @impl true
  def gateware, do: "hls_usb_host"
end
