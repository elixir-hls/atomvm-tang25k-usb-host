# atomvm-tang25k-usb-host

A USB 2.0 high-speed host on a USB3300 ULPI PHY, or on a soft PHY with no PHY chip, for
[atomvm-tang25k-hls](https://github.com/elixir-hls/atomvm-tang25k-hls) (with [elixir-hls](https://github.com/elixir-hls/elixir-hls)): a block
package (`EHLS.Blocks`) whose bulk IN engine feeds a pipeline directly, so a device's data
stream never passes through the CPU.

In the application's mix.exs, beside its target:

```elixir
{:atomvm_tang25k_usb_host, "~> 0.1"}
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
| `:usb_host` | peripheral | The host alone, for the CPU's control / bulk transfers |

Supported for now: what the FM radio ([atomvm-fm-radio](https://github.com/elixir-hls/atomvm-fm-radio))
needs. In a pipeline that is bulk IN (`usb_bulk_in()`) only: there are no blocks for bulk
OUT, interrupt or isochronous transfers. From the CPU, the C library below does control
transfers and single transactions, enough to enumerate and set up a device.

Device drivers are written in Elixir on `:usb_host` (lib/usb_host.erl, NIFs in
src/usb_host_nif.c): bus reset, enumeration (directly or behind a USB 2.0 hub), control
transfers, the bulk IN engine's start / stop / counters, the host's state for diagnosis.
[atomvm-tang25k-rtlsdr](https://github.com/elixir-hls/atomvm-tang25k-rtlsdr) is one. How
to write one: [docs/driver-guide.md](docs/driver-guide.md) ([日本語](docs/driver-guide.ja.md)).

Underneath is the C library (src/usb/, built into AtomVM when the SoC has the host), which a
driver in C can use directly: ULPI register access (`ulpi.h`), bus reset with the high-speed
handshake and SOF, the bulk IN engine (`usbh.h`), transactions and control transfers with
retries (`usb_xfer.h`), enumeration with split transactions for full-speed devices behind a
hub (`usb_enum.h`).

The hardware (gateware/usbh.py, gateware/rtl/usb/): the ULPI link layer, SOF, the HS
chirp, transactions, the bulk IN engine (two 512-byte banks, NAK pacing), the transaction
arbiter. The link gives a packet up when the PHY does not take its TXCMD (255 clocks without
NXT) instead of hanging.

## Pins

Default: PMOD J4 / J5 of the Sipeed Tang Primer 25K Dock (the timing-critical ones in one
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

## The ULPI link in elixir-hls

The link to the USB3300 is also written in elixir-hls: gateware/ehls/ulpi_link.ex, a `definstance`
on the PHY's 60 MHz clock (`clock_domain`) with one clocked `transform` whose state is the link's
registers. Its output is combinational (`output: :comb`), so `data_oe` and `tx_ack` follow the raw
DIR / NXT in the same cycle, and `data_o` / `stp` come out of their registers as IOB outputs.
`ulpi_link: "ehls"` builds the host with it:

```elixir
use EHLS, blocks: [{EHLS.USBHost, ulpi_link: "ehls"}]
```

The package carries the generated Verilog (gateware/rtl/usb/ulpi_link_ehls.v, the ports of
ulpi_link.v), so an application needs only its own elixir-hls. After a change to ulpi_link.ex:

```sh
ELIXIR_HLS=../elixir-hls CIRCT_BIN=<CIRCT bin directory> sh gateware/ehls/gen_ehls.sh ulpi_link
sh test/sim/run.sh
```

`test/sim/run.sh` runs both links side by side on random bus traffic, with resets in between, and
compares every output in every cycle. Both keep their pad registers sampling through reset
(`reg(:ulpi, reset: false)`). What differs is what a reset clears besides: the elixir-hls link clears
all its other registers, while the hand-written one keeps some through it (the last RX CMD and read
value, the debug counters); the comparison takes those where they are meant (`rx_data` with
`rx_valid`, the read value when a read is done, `rxcmd` once a new RX CMD came).

## The soft PHY (no PHY chip)

`{EHLS.USBHost, phy: "soft"}` runs the host on a USB 2.0 HS PHY inside the FPGA: Dock J4, a few
resistors and two LVDS input pairs used as comparators, 4x oversampling at 960 MHz
(gateware/softphy.py, gateware/rtl/softphy/, after [ciniml/fpga_samples](https://github.com/ciniml/fpga_samples)'
`UsbPhy`). The link is `utmi_host_link.v` on the PHY's UTMI; it answers the ULPI register accesses
of src/ as a USB3300 does (ID 0424:0004), so the C library and the blocks are the same.

```elixir
use EHLS, blocks: [{EHLS.USBHost, phy: "soft"}]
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
{EHLS.USBHost, phy: "soft", pins: [dx_p: "F5", dx_n: "G5", cmpdp_p: "G7", cmpdp_n: "G8",
                                   term_dp: "H8", term_dn: "H7", cmpdm_p: "H5", cmpdm_n: "J5"]}
```

On the board besides: VREF ≈ 130 mV (1.8k / 75R from 3.3 V, 1 µF + 0.1 µF), 15k pull-downs on
D+ / D- (the host's), ESD protection with low capacitance, and VBUS 5 V for the device (from the
Dock's 5 V, with a fuse; a PMOD has only 3.3 V).

The PHY's clocks are `usbphy_pclk` (120 MHz) and `usbphy_clk60` (60 MHz, the host's link clock) in
the timing report; they are constrained by the package. Their margin moves with the placement
(the FM radio: +0.6% to +6.7% on usbphy_pclk), so an application usually accepts it in its
hls.env: `export EHLS_MARGIN_WAIVE='usbphy_pclk,usbphy_clk60'` (they still have to meet the
constraint). With the PHY on J4 the RPi display keeps J6 (its default) and I2S J5; the
pins of the blocks are the application's to set, and pins used twice stop the build.

Another PHY with a UTMI: its package makes the host before the blocks use it,
`hls_usb_host.add_host(soc, utmi, link="utmi")` with a `usbh.UTMI()` record it drives (the clock
and the signals into the link), and constrains its own clock.

From usb-rtl-sdr-tang25k and usb-rtl-sdr-tv.

## License

Apache-2.0 (see [LICENSE](LICENSE)), except the files from ciniml/fpga_samples in
gateware/rtl/softphy/ (marked in each file and in its README): Boost Software License 1.0
(gateware/rtl/softphy/LICENSE_1_0.txt).
