# atomvm-tang25k-usb-host

A USB 2.0 high-speed host on a USB3300 ULPI PHY or on a PHY inside the FPGA (the soft PHY), for
[atomvm-tang25k-hls](https://github.com/elixir-hls/atomvm-tang25k-hls) (with [elixir-hls](https://github.com/elixir-hls/elixir-hls)): a block
package (`EHLS.Blocks`) whose bulk IN engine feeds a pipeline directly, so a device's data
stream never passes through the CPU.

In the application's mix.exs, beside its target:

```elixir
{:atomvm_tang25k_usb_host, "~> 0.3"}
```

```elixir
use EHLS, blocks: [EHLS.USBHost]

definstance iq do
  usb_bulk_in() |> ... 
end
```

| | Kind | |
|---|---|---|
| `usb_bulk_in()` | source | The payload of a continuous bulk IN, one byte per word; the device driver sets up the device and the engine (endpoint, address, data toggle) |

The host is built whenever the package is in `blocks:`, also with no pipeline using `usb_bulk_in()`
(the CPU's control transfers alone).

Supported for now: what the FM radio ([atomvm-fm-radio](https://github.com/elixir-hls/atomvm-fm-radio))
needs. In a pipeline that is bulk IN (`usb_bulk_in()`) only: there are no blocks for bulk
OUT, interrupt or isochronous transfers. From the CPU, control transfers on endpoint 0, enough
to enumerate and set up a device.

Device drivers are written in Elixir on `:usb_host` (lib/usb_host.erl): bus reset, enumeration (directly or behind a USB 2.0 hub), control
transfers, the bulk IN engine's start / stop / counters, the host's state for diagnosis.
[atomvm-tang25k-rtlsdr](https://github.com/elixir-hls/atomvm-tang25k-rtlsdr) is one. How
to write one: [docs/driver-guide.md](docs/driver-guide.md) ([日本語](docs/driver-guide.ja.md)).

Underneath is one Elixir process, `EHLS.USBHost.Driver` (lib/usb_host_driver.ex), that owns the host's
registers and packet buffers (through the runtime's `reg_read` / `reg_write` / `memory_read` / `memory_write`),
so that its callers take turns: the PHY's registers over ULPI, the bus reset around the package's circuit (VBUS,
the attach, the reset with the high-speed handshake, the recovery), control transfers with retries (the step
below), enumeration with split transactions for full-speed devices behind a hub. Its time is the package's
microframe count (`uframe`, counted on the PHY's clock whether SOF runs or not): the microframes since it last
looked go to the step as one event. `mix test` runs it against a model of the bus (test/support/fake_usb.ex):
the registers the host has, a hub, devices behind it; test/driver_random_test.exs gives it random answers (NAKs,
errors, NYETs, a CPU looking late) and checks what must hold whatever they are (it ends, the 500 ms NAK limit,
success when nothing should fail it).

On the board the driver and `EHLS.USBHost.HW` (the registers and buffers by name) run as C (`use EHLS, on: :nif`,
elixir-hls' `EHLS.NIF.Module`): the board build makes their C from this Elixir and lists in `<module>.callouts`
what goes back to the BEAM (`:timer.sleep`, `:io.format`). The driver is declared `direct: true`: a caller placed as
C calls its `handle_call/3` directly, in the caller's process, as one NIF call, its state held by the runtime. On the
host (`mix test`), and with an elixir-hls without `on: :nif`, they run as Elixir.

The hardware is written in elixir-hls (lib/hls_usb_host.ex and the modules beside it in lib/): the ULPI link layer,
SOF, the HS chirp, the bus reset (SE0, the chirp, high speed and SOF in one step on the PHY's
clock, whose deadlines the CPU cannot keep), transactions, the bulk IN engine (two 512-byte banks,
NAK pacing), the transaction arbiter, the packet buffers, and the CPU's registers across to the
PHY's clock. The
link gives a packet up when the PHY does not take its TXCMD (255 clocks without NXT) instead of
hanging.

## Pins

The USB3300's default: PMOD J4 / J5 of the Sipeed Tang Primer 25K Dock (the timing-critical ones in one
bank; CLK on a clock-capable pin):

| Signal | Pin | Dock |
|---|---|---|
| `clk` | j4:3 | J4-5 (C11) |
| `data` | j5:1 j5:5 j5:0 j5:4 j4:7 j4:6 j4:5 j4:4 | DATA0..3 J5-9..12, DATA4..7 J4-6, 8, 10, 12 |
| `dir` | j4:2 | J4-7 (B11) |
| `nxt` | j4:1 | J4-9 (D11) |
| `stp` | j4:0 | J4-11 (G11) |
| `rst` | j5:3 | J5-5 (L5) |

Other pins: `use EHLS, blocks: [{EHLS.USBHost, pins: [stp: "j4:0", ...]}]`. The PHY's RESET can
be left unconnected (USB3300 modules pull it down); a RESET wire picking up a neighbouring
signal knocks the PHY out.

These pins take J5-9 (E11, `j5:1`) and J5-5 (L5, `j5:3`), which
[atomvm-tang25k-i2s](https://github.com/elixir-hls/atomvm-tang25k-i2s) uses by default; pins used
twice stop the build. With I2S on the free pins of J5, as the FM radio runs on the board:

```elixir
use EHLS, blocks: [EHLS.USBHost, {EHLS.I2S, pins: [lrclk: "j5:2", bclk: "j5:6", dout: "j5:7"]}]
```

## The host in elixir-hls

`EHLS.USBHost` is a package written in elixir-hls: its circuits are compiled with the
application, like its own. Each block is a module of lib/ with its step, a clocked
`transform` whose state is the block's registers, and one `definstance` placing it on the
package's wires on the PHY's 60 MHz clock; `EHLS.USBHost.Control` has the CPU's registers
`usbh_*` and the crossings between the two clocks.

A simulation checks it (iverilog 12):

```sh
CIRCT_BIN=<CIRCT bin directory> sh test/bench/run.sh
```

It runs elixir-hls' `mix ehls.verilog` from this package's Mix project
(elixir_hls 0.2 or later; `ELIXIR_HLS=<elixir-hls checkout>` builds with that checkout instead).
It builds the whole host as a SoC without a CPU (`mix ehls.verilog --soc`) and drives it as the driver does (the PHY's
registers, bus reset with the HS handshake (`reset_cmd`), SOF, a control transfer, NAK, PING, OUT, data at an
offset in the buffers (`xfer_off`), the bulk IN engine, the ULPI clock's frequency, the microframe count (the package's), register commands written while CLKOUT is stopped) on a USB3300
model with a device behind it (test/bench/ulpi_phy_model.v); what the CPU reads and what the device
sees must be as in test/bench/expected.log.

The control transfer is a step too, `EHLS.USBHost.Ctrl.ctrl_step` (lib/usb_ctrl.ex): one event at a time (a
request, a transaction's answer, microframes passed: one at each SOF in a circuit, any number from the CPU), one
action back (the next transaction, or the transfer's end), as
the USB 2.0 specification has it (NAKs for 500 ms, errors, repeated packets, NYET and PING, STALL, split
transactions behind a hub). The whole transfer is one function, `ctrl_transfer(req, hw)`: `xfer_loop` takes the request
and a sample of `xfer_stat`, `uframe` and the CPU's time each round, gives `ctrl_step` the microframes
before each answer and waits for the next microframe after a NYET, ends a transfer whose engine or microframes
stand still for 2 ms with -ETIMEDOUT, and writes each transaction into `xfer_split`, `xfer_off`, `xfer_cmd`. The
driver calls it once per transfer; on the board it is C inside the driver's C. `mix test` runs it against a device model written in
Elixir (test/support/), given as `hw`.

The CPU writes the packet buffers in whole 32-bit words: a write with only some
byte enables set writes the whole word (elixir-hls memories). `EHLS.Memory`'s `put_elem` reads the word and writes it back with one element changed.

## The soft PHY (no PHY chip)

`phy: "soft"` runs the host on a USB 2.0 HS PHY inside the FPGA: Dock J4, a few resistors and two
LVDS input pairs used as comparators, 4x oversampling at 960 MHz (after
[ciniml/fpga_samples](https://github.com/ciniml/fpga_samples)' `UsbPhy`). Only what needs Gowin's
primitives is Verilog (gateware/rtl/softphy/: the serialisers, the clocks and their start-up order),
placed beside the circuits (`verilog/1` of `EHLS.Blocks`) with its pins and clock constraints; the
rest is elixir-hls: the front end on the PHY's 120 MHz clock (`EHLS.USBHost.SoftFront`: squelch, clock /
data recovery, bytes, the FS / LS view), the line coding on its 60 MHz clock (`EHLS.USBHost.SoftLine`:
NRZI, bit stuffing, SYNC / EOP, HS / FS / LS) and the link, `EHLS.USBHost.UTMILink`, which answers the
register accesses as a USB3300 does (ID 0424:0004), so the driver and the other blocks are the same for
both PHYs. The two clocks come from one PLL, so the circuits cross between them with
`cdc(..., mode: :related)`, one register.

The PHY decides which circuits are built, so it is an option of the build, in the application's
config (as the package's circuits are compiled with it):

```elixir
# config/config.exs
config :elixir_hls, block_options: [{EHLS.USBHost, phy: "soft"}]
```

The PMOD board's pins (FPGA balls; each pair a differential pair of the FPGA, in 3.3 V banks).
Default J4; the same board fits J6 at the same positions, with `pins:`:

| PMOD | J4 (default) | J6 | Signal | I/O | On the board |
|---|---|---|---|---|---|
| 1 / 7 | G11 / G10 | F5 / G5 | `dx_p` / `dx_n`: D+ / D-, transmit and receive | LVCMOS33D | 100R in series |
| 2 / 8 | D11 / D10 | G7 / G8 | `cmpdp_p` / `cmpdp_n`: D+ / VREF | LVDS25 in | D+ direct, VREF |
| 4 / 10 | C11 / C10 | H5 / J5 | `cmpdm_p` / `cmpdm_n`: VREF / D- (inverted in the RTL) | LVDS25 in | VREF, D- direct |
| 3 / 9 | B11 / B10 | H8 / H7 | `term_dp` / `term_dn`: HS termination | LVCMOS33 | 36R to D+ / D- |

```elixir
# the board on J6
config :elixir_hls,
  block_options: [
    {EHLS.USBHost, phy: "soft", pins: [dx_p: "j6:0", dx_n: "j6:4", cmpdp_p: "j6:1", cmpdp_n: "j6:5",
                                       cmpdm_p: "j6:3", cmpdm_n: "j6:7", term_dp: "j6:2", term_dn: "j6:6"]}
  ]
```

On the board besides: VREF ≈ 130 mV (1.8k / 75R from 3.3 V, 1 µF + 0.1 µF), 15k pull-downs on
D+ / D- (the host's), ESD protection with low capacitance, and VBUS 5 V for the device (from the
Dock's 5 V, with a fuse; a PMOD has only 3.3 V).

The PHY's clocks are `usbphy_pclk` (120 MHz) and `usbphy_clk60` (60 MHz, the host's clock) in the
timing report, constrained by the package. With the PHY on J4 the RPi display keeps J6 (its
default) and I2S J5.

The host before this package, in Python (LiteX) with hand-written Verilog and the C driver, including the
soft PHY's placement, is at the tag v0.2.0.

From usb-rtl-sdr-tang25k and usb-rtl-sdr-tv.

## License

Apache-2.0 (see [LICENSE](LICENSE)), except what comes from ciniml/fpga_samples, marked in each file:
files in gateware/rtl/softphy/ (see its README) and the soft PHY's logic after it (lib/soft_front.ex,
lib/soft_line.ex): Boost Software License 1.0 (gateware/rtl/softphy/LICENSE_1_0.txt).
