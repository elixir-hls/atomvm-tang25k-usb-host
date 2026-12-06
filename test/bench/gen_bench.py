#!/usr/bin/env python3
"""
The whole host as a SoC without a CPU, for test/bench/tb_host_bench.v: its CSRs and its packet buffers on a
Wishbone bus the testbench drives (ports wb_*), its ULPI pads as the board has them (J4 / J5).

  gen_bench.py ref <out>          the host of gateware/usbh.py (hls_usb_host.host)
  gen_bench.py pkg <out> <hw>     the package EHLS.USBHost written in elixir-hls, compiled into <hw> (its wirings,
                                  the circuits' .sv made by CIRCT): hls_litex.add_hls, elixir-hls' LiteX backend
                                  on PYTHONPATH

Writes <out>/top.v, <out>/sources.txt (the Verilog the top instantiates, one path a line) and <out>/csr.vh (the
CSRs' byte addresses, `define CSR_<NAME> as the C's CSR_USBH_<NAME>_ADDR; USBH_BUF the packet buffers' window).
"""
import os
import re
import sys

from migen import ClockDomain, Signal
from litex.build.generic_platform import GenericPlatform, IOStandard, Pins, Subsignal
from litex.build.sim.common import sim_special_overrides
from litex.soc.integration.soc_core import SoCCore
from litex.soc.interconnect import wishbone
from litex.gen import LiteXModule

HERE = os.path.dirname(os.path.abspath(__file__))
# the system clock's nominal frequency: 100 kHz, so that a "second" (ulpi_freq) is 100000 clocks, 2 ms of the
# testbench's 50 MHz; ulpi_freq_value then reads the ULPI clock's cycles in 2 ms (about 120000)
SYS_CLK_FREQ = 100e3

_io = [
    ("sys_clk", 0, Pins(1), IOStandard("LVCMOS33")),
    ("sys_rst", 0, Pins(1), IOStandard("LVCMOS33")),
    ("wb", 0,
     Subsignal("adr", Pins(30)), Subsignal("dat_w", Pins(32)), Subsignal("dat_r", Pins(32)),
     Subsignal("sel", Pins(4)), Subsignal("cyc", Pins(1)), Subsignal("stb", Pins(1)),
     Subsignal("ack", Pins(1)), Subsignal("we", Pins(1)),
     IOStandard("LVCMOS33")),
]
# (the Dock's connectors as far as the host's pins go)
_connectors = [
    ("j4", " ".join(f"J4_{i}" for i in range(10))),
    ("j5", " ".join(f"J5_{i}" for i in range(10))),
]


class _CRG(LiteXModule):
    def __init__(self, platform):
        self.cd_sys = ClockDomain()
        self.comb += [self.cd_sys.clk.eq(platform.request("sys_clk")),
                      self.cd_sys.rst.eq(platform.request("sys_rst"))]


class Bench(SoCCore):
    # (the CSRs where the board has them, apart from the windows the bus allocates)
    mem_map = {**SoCCore.mem_map, "csr": 0xf0000000}

    def __init__(self, platform):
        SoCCore.__init__(self, platform, SYS_CLK_FREQ, cpu_type=None, integrated_rom_size=0,
                         integrated_sram_size=0, with_uart=False, with_timer=False, ident="")
        self.crg = _CRG(platform)
        pads = platform.request("wb")
        wb = wishbone.Interface(data_width=32, address_width=32, addressing="word")
        self.bus.add_master("tb", wb)
        self.comb += [wb.adr.eq(pads.adr), wb.dat_w.eq(pads.dat_w), pads.dat_r.eq(wb.dat_r),
                      wb.sel.eq(pads.sel), wb.cyc.eq(pads.cyc), wb.stb.eq(pads.stb), pads.ack.eq(wb.ack),
                      wb.we.eq(pads.we), wb.cti.eq(0), wb.bte.eq(0)]


def csr_defines(soc, gateware):
    """The CSRs of the host (`gateware`'s region), as the driver has them: each CSR its words (32-bit bus words)."""
    lines = []
    for name, region in soc.csr_regions.items():
        if name != gateware:
            continue
        address = region.origin
        for csr in region.obj:
            short = csr.name[len(name) + 1:] if csr.name.startswith(name + "_") else csr.name
            lines.append(f"`define CSR_{short.upper()} 32'h{address:08x}")
            address += 4 * ((csr.size + region.busword - 1) // region.busword)
    return lines


def main():
    variant, out = sys.argv[1], os.path.abspath(sys.argv[2])
    os.makedirs(out, exist_ok=True)
    platform = GenericPlatform("bench", _io, _connectors)
    soc = Bench(platform)
    if variant == "ref":
        sys.path.insert(0, os.path.join(HERE, "..", "..", "gateware"))
        import hls_usb_host
        host = hls_usb_host.host(soc)
        # (no pipeline: the bulk IN bytes dropped, as the package drops them without one)
        soc.comb += host.iq.ready.eq(1)
        region = "usbh"
    else:
        import hls_litex
        # (the options a device's toolchain has, set by the backend)
        platform.toolchain.options = {}
        hls_litex.add_hls(soc, sys.argv[3])
        region = "usbh"
    # (the reset synchronizers as flip-flops, as LiteX's simulation has them)
    verilog = platform.get_verilog(soc, name="top", special_overrides=sim_special_overrides)
    # (written from out: the memories' contents, top_*.init, go where top.v reads them)
    cwd = os.getcwd()
    os.chdir(out)
    verilog.write("top.v")
    os.chdir(cwd)
    # (LiteX's Gray decoder, FreqMeter's: a combinational block reading what it assigns, with non-blocking
    # assignments, retriggers itself forever in iverilog; blocking ones settle in order)
    with open(os.path.join(out, "top.v")) as f:
        text = f.read()
    text = re.sub(r"(gray_decoder_o_comb(\[\d+\])?) <= ", r"\1 = ", text)
    with open(os.path.join(out, "top.v"), "w") as f:
        f.write(text)
    with open(os.path.join(out, "sources.txt"), "w") as f:
        for path, _language, _library, *_ in platform.sources:
            f.write(os.path.abspath(path) + "\n")
    buf = soc.bus.regions["usbh_buf"].origin if "usbh_buf" in soc.bus.regions else soc.bus.regions["usbh_mem"].origin
    with open(os.path.join(out, "csr.vh"), "w") as f:
        f.write("\n".join(csr_defines(soc, region) + [f"`define USBH_BUF 32'h{buf:08x}"]) + "\n")
    print(out)


if __name__ == "__main__":
    main()
