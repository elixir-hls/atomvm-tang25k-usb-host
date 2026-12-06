"""
USB 2.0 high-speed host for elixir-hls / atomvm-tang25k-hls (EHLS.USBHost on the Elixir side,
EHLS.Blocks), on a USB3300 ULPI PHY or on the soft PHY in the FPGA (option phy):

  usb_bulk_in  source: the payload bytes of a continuous bulk IN (the endpoint and device
               address set by the CPU, bulk_ctrl), one byte per word
  usb_host     peripheral: the host alone (control / bulk transactions from the CPU)

Both share one host per SoC (soc.usbh, CSRs usbh_*, packet buffers usbh_buf); the CPU side is
EHLS.USBHost.Driver, lib/usb_host_driver.ex (ULPI registers, bus reset and the HS handshake, transactions, enumeration, hubs).

PHY (configure, option phy):
  "usb3300" (default): a USB3300 module on PMOD J4 / J5 of the Sipeed Tang Primer 25K Dock (PINS, as
             in usb-rtl-sdr-tang25k). The PHY's RESET may be left unconnected (the module pulls it down).
  "soft"   : the soft PHY (softphy.py, rtl/softphy/) on Dock J4 (softphy.SOFT_PINS; J6: SOFT_PINS_J6), through the UTMI
             (USBHost link "utmi"). The C side is the same for both.
An application moves the pins with pins: over the chosen PHY's names, e.g.
  use EHLS, blocks: [{EHLS.USBHost, pins: [stp: "j4:0"]}]
  use EHLS, blocks: [{EHLS.USBHost, phy: "soft", pins: [dx_p: "F5", dx_n: "G5", ...]}]   # the board on J6
The USB3300's link can be the one written in elixir-hls (ehls/ulpi_link.ex, generated into
rtl/usb/ulpi_link_ehls.v):
  use EHLS, blocks: [{EHLS.USBHost, ulpi_link: "ehls"}]
Another PHY with a UTMI: its package calls add_host(soc, utmi, link="utmi") before the blocks here.
"""
from litex.build.generic_platform import IOStandard, Pins, Subsignal
from litex.gen import LiteXModule
from litex.soc.integration.soc import SoCRegion
from litex.soc.interconnect import stream

from usbh import USBHost, ULPI_RTLS
import softphy

PHYS = ("usb3300", "soft")
PHY = "usb3300"
# the ULPI link's RTL (usbh.ULPI_RTLS): "verilog" (rtl/usb/ulpi_link.v) or "ehls" (generated from
# ehls/ulpi_link.ex); only for phy "usb3300"
ULPI_RTL = "verilog"

# signal -> LiteX connector pins (Dock: J4 / J5; the timing-critical ones in one bank,
# CLK = C11 GCLKT_13)
PINS = {
    "clk":  "j4:3",                                      # J4-5  C11
    # DATA0..3 = J5-9, 10, 11, 12 (E11 E10 A11 A10); DATA4..7 = J4-6, 8, 10, 12 (C10 B10 D10 G10)
    "data": "j5:1 j5:5 j5:0 j5:4 j4:7 j4:6 j4:5 j4:4",
    "dir":  "j4:2",                                      # J4-7  B11
    "nxt":  "j4:1",                                      # J4-9  D11
    "stp":  "j4:0",                                      # J4-11 G11
    "rst":  "j5:3",                                      # J5-5  L5
}
# phy "soft": the soft PHY's balls (default Dock J4, see softphy.py)
SOFT_PINS = dict(softphy.SOFT_PINS)


def configure(options):
    """options: {"phy": "usb3300" | "soft", "pins": {signal: pins}, "ulpi_link": "verilog" | "ehls"}
    (pins over the PHY's names: PINS, or softphy.SOFT_PINS for the soft PHY)."""
    global PHY, ULPI_RTL
    for k in options:
        if k not in ("phy", "pins", "ulpi_link"):
            raise SystemExit(f"hls_usb_host: unknown option {k} (phy, pins, ulpi_link)")
    PHY = options.get("phy", PHY)
    if PHY not in PHYS:
        raise SystemExit(f"hls_usb_host: phy is one of {', '.join(PHYS)}, not {PHY!r}")
    if PHY == "soft" and "ulpi_link" in options:
        raise SystemExit("hls_usb_host: ulpi_link is for phy usb3300 (the soft PHY has a UTMI)")
    ULPI_RTL = options.get("ulpi_link", ULPI_RTL)
    if ULPI_RTL not in ULPI_RTLS:
        raise SystemExit(f"hls_usb_host: ulpi_link is one of {', '.join(ULPI_RTLS)}, not {ULPI_RTL!r}")
    table = SOFT_PINS if PHY == "soft" else PINS
    for sig, pins in options.get("pins", {}).items():
        if sig not in table:
            raise SystemExit(f"hls_usb_host: unknown pin {sig} for phy {PHY} (one of {', '.join(table)})")
        table[sig] = pins



def add_host(soc, pads, link="ulpi"):
    """Make the SoC's USB host on a given PHY: pads = the ULPI pads (link "ulpi") or a
    usbh.UTMI record (link "utmi", a PHY in the FPGA). Another PHY's package calls this before
    the first host(soc); without it, host(soc) makes the host on the PHY chosen in configure."""
    if hasattr(soc, "usbh"):
        raise SystemExit("hls_usb_host: the SoC has a USB host already")
    soc.usbh = USBHost(soc.platform, pads, soc.sys_clk_freq, link=link, ulpi_rtl=ULPI_RTL)
    soc.bus.add_slave("usbh_buf", soc.usbh.bus,
                      SoCRegion(origin=0x90000000, size=0x1000, cached=False))
    return soc.usbh


def host(soc):
    """The SoC's USB host (made on first use, on the PHY chosen in configure unless add_host came
    first)."""
    if not hasattr(soc, "usbh"):
        platform = soc.platform
        if PHY == "soft":
            soc.usbh_phy = softphy.SoftPHY(platform, SOFT_PINS)
            return add_host(soc, soc.usbh_phy.utmi, link="utmi")
        platform.add_extension([
            ("ulpi", 0, *[Subsignal(s, Pins(PINS[s])) for s in
                          ("clk", "data", "dir", "nxt", "stp", "rst")], IOStandard("LVCMOS33")),
        ])
        add_host(soc, platform.request("ulpi"))
    return soc.usbh


class UsbBulkIn(LiteXModule):
    """Source: the payload bytes of the USB host's continuous bulk IN, one byte per word
    (bits 7..0). The CPU sets the device up and starts the engine; while the pipeline is
    stopped the bytes are dropped, so the engine never waits on stale data."""
    source_width = 8            # the platform's link after it needs only the byte
    source_signed = False

    def __init__(self, soc, enable):
        self.source = stream.Endpoint([("data", 32)])
        iq = host(soc).iq
        self.comb += [
            self.source.valid.eq(iq.valid & enable),
            self.source.data.eq(iq.data),
            iq.ready.eq(self.source.ready | ~enable),
        ]


BLOCKS = {"usb_bulk_in": UsbBulkIn}
PERIPHERALS = {"usb_host": host}
