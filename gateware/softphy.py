"""
The soft USB 2.0 HS PHY (rtl/softphy/) for USBHost(link="utmi"), on the pins of a Tang Primer 25K.

    phy = SoftPHY(platform, pins)          # pins: SOFT_PINS' names -> balls
    USBHost(platform, phy.utmi, sys_clk_freq, link="utmi")

Line (per D+ / D-): the pin through 100R to the line (dx_p / dx_n, an LVCMOS33D pair: the driver and
the differential receiver), a comparator pair (LVDS25) against VREF (cmpdp: D+ / VREF, cmpdm: VREF / D-,
the latter inverted in the RTL), and a 36R termination to ground switched by a pin (term_dp / term_dn).
VBUS comes from the board, no pull-up (a host). Each pair must be a differential pair of the FPGA (P / N, as
DX_P / DX_N, CMP*_P / CMP*_N) in a 3.3 V bank: Dock J4 by default (DX in bank 7, the rest in bank 6);
J6 has the same pairs at the same PMOD positions (all in bank 1), SOFT_PINS_J6. A bank with an on-chip differential termination gets it
switched off (DIFF_RESISTOR=OFF); banks 2, 6 and 10 have none (and Gowin refuses the attribute there).

Clocks: the board's 50 MHz (ClockSignal("por")) -> PLL 60 MHz -> PLL 960 / 480 MHz -> the PHY's pclk
(120 MHz) and clk60 (60 MHz, the UTMI clock: USBHost's ulpi domain). They are constrained here as base
clocks on the primitives' outputs, one asynchronous group (they meet the SoC only through
synchronisers). The two CLKDIVs (from 960 and 480 MHz) leave reset up to one FCLK period apart, at most one 480 MHz
period: 2.1 ns setup uncertainty
between them, as in the author's timing_sl.sdc. Names: usbphy_f960, usbphy_f480, usbphy_pclk, usbphy_clk60.
"""
import os

from migen import ClockSignal, Instance, Signal
from litex.build.generic_platform import IOStandard, Misc, Pins, Subsignal
from litex.gen import LiteXModule

from usbh import UTMI

RTL_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "rtl", "softphy")
SOURCES = ["usb_pkg.sv", "usb_phy_rx.sv", "usb_phy_tx.sv", "usb_phy.sv", "bit_gearbox.sv", "usb_cdr.v",
           "usb_phy_gowin_sl.v", "pll_usb60.v", "pll_hs960.v", "softphy_utmi.v"]

# GW5A-25 MG121 (the Tang Primer 25K's package): the balls of the banks without the on-chip differential
# termination (2, 6, 10; Gowin's MBGA121N table)
NO_DIFF_RESISTOR = set("""G1 G2 J1 J2 J4 K1 K2 K4 L1 L2 L3 L4 A10 A11 B10 B11 C10 C11 D10 D11 E10 E11
                          A2 A3 B1 C1""".split())

# balls of Dock J4 (the soft PHY's PMOD board; the display keeps J6, its default)
SOFT_PINS = {
    "dx_p": "G11", "dx_n": "G10",         # PMOD 1 / 7, through 100R to D+ / D-
    "cmpdp_p": "D11", "cmpdp_n": "D10",   # PMOD 2 / 8: D+ / VREF
    "cmpdm_p": "C11", "cmpdm_n": "C10",   # PMOD 4 / 10: VREF / D-
    "term_dp": "B11", "term_dn": "B10",   # PMOD 3 / 9: 36R terminations
}
# the same board on Dock J6 (pins: in the application's options)
SOFT_PINS_J6 = {
    "dx_p": "F5", "dx_n": "G5",
    "cmpdp_p": "G7", "cmpdp_n": "G8",
    "cmpdm_p": "H5", "cmpdm_n": "J5",
    "term_dp": "H8", "term_dn": "H7",
}


class SoftPHY(LiteXModule):
    def __init__(self, platform, pins=SOFT_PINS, name="softphy_utmi"):
        V = Misc("BANK_VCCIO=3.3")

        def off(pin):           # the termination switched off where the bank has one
            ball = platform.constraint_manager.connector_manager.resolve_identifiers([pins[pin]])[0]
            return [] if ball in NO_DIFF_RESISTOR else [Misc("DIFF_RESISTOR=OFF")]
        platform.add_extension([
            ("usb_softphy_dx", 0,
             Subsignal("p", Pins(pins["dx_p"])), Subsignal("n", Pins(pins["dx_n"])),
             IOStandard("LVCMOS33D"), Misc("PULL_MODE=NONE"), *off("dx_p"), Misc("DRIVE=8"), V),
            ("usb_softphy_cmpdp", 0,
             Subsignal("p", Pins(pins["cmpdp_p"])), Subsignal("n", Pins(pins["cmpdp_n"])),
             IOStandard("LVDS25"), Misc("PULL_MODE=NONE"), *off("cmpdp_p"), V),
            ("usb_softphy_cmpdm", 0,
             Subsignal("p", Pins(pins["cmpdm_p"])), Subsignal("n", Pins(pins["cmpdm_n"])),
             IOStandard("LVDS25"), Misc("PULL_MODE=NONE"), *off("cmpdm_p"), V),
            ("usb_softphy_term", 0,
             Subsignal("dp", Pins(pins["term_dp"])), Subsignal("dn", Pins(pins["term_dn"])),
             IOStandard("LVCMOS33"), Misc("PULL_MODE=NONE"), Misc("DRIVE=8"), V),
        ])
        dx, cdp, cdm, term = (platform.request(f"usb_softphy_{n}") for n in ("dx", "cmpdp", "cmpdm", "term"))

        self.utmi = u = UTMI()
        self.pll_locked = Signal()
        self.specials += Instance("softphy_utmi", name=name,
            i_clk_ref=ClockSignal("por"), o_clk60_o=u.clk,
            io_usb_dx_p=dx.p, io_usb_dx_n=dx.n,
            i_usb_cmpdp_p=cdp.p, i_usb_cmpdp_n=cdp.n, i_usb_cmpdm_p=cdm.p, i_usb_cmpdm_n=cdm.n,
            io_usb_term_dp=term.dp, io_usb_term_dn=term.dn,
            i_utmi_data_out=u.tx_data, i_utmi_txvalid=u.txvalid, o_utmi_txready=u.txready,
            o_utmi_data_in=u.rx_data, o_utmi_rxactive=u.rxactive, o_utmi_rxvalid=u.rxvalid,
            o_utmi_rxerror=u.rxerror, o_utmi_linestate=u.linestate,
            i_utmi_opmode=u.opmode, i_utmi_xcvrselect=u.xcvrselect, i_utmi_termselect=u.termselect,
            i_phy_reset=u.reset, o_pll_locked=self.pll_locked)
        for f in SOURCES:
            platform.add_source(os.path.join(RTL_DIR, f))

        P = f"{name}/u_pll_os/PLLA_inst"
        platform.extra_sdc = getattr(platform, "extra_sdc", []) + [
            f"create_clock -name usbphy_f960 -period 1.0417 -waveform {{0 0.5208}} [get_pins {{{P}/CLKOUT0}}]",
            f"create_clock -name usbphy_f480 -period 2.0833 -waveform {{0 1.0417}} [get_pins {{{P}/CLKOUT1}}]",
            f"create_clock -name usbphy_pclk -period 8.3333 -waveform {{0 4.1667}} [get_pins {{{name}/u_phy/u_clkdiv_p/CLKOUT}}]",
            f"create_clock -name usbphy_clk60 -period 16.6667 -waveform {{0 8.3333}} [get_pins {{{name}/u_phy/u_clkdiv_60/CLKOUT}}]",
            "set_clock_groups -asynchronous -group [get_clocks {usbphy_f960 usbphy_f480 usbphy_pclk usbphy_clk60}]",
            "set_false_path -from [get_clocks {usbphy_pclk}] -to [get_clocks {usbphy_f960 usbphy_f480}]",
            "set_clock_uncertainty -setup -from [get_clocks {usbphy_clk60}] -to [get_clocks {usbphy_pclk}] 2.1",
            "set_clock_uncertainty -setup -from [get_clocks {usbphy_pclk}] -to [get_clocks {usbphy_clk60}] 2.1",
        ]
