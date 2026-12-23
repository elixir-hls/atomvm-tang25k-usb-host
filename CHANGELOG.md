# Changelog

## Unreleased

- **Renamed:** the package `atomvm_tang25k_usb_host` is `ehls_usb_host`. The modules keep their names. Needs elixir_hls 0.4.

## 0.4.0 (2026-12-21)

Needs elixir_hls 0.3.0.

- The soft PHY's logic in elixir-hls (stage B): the front end on its 120 MHz clock (`EHLS.USBHost.SoftFront`:
  squelch, clock / data recovery, bytes, the FS / LS view, the serialiser's words) and the line coding on its 60 MHz
  clock (`EHLS.USBHost.SoftLine`: NRZI, bit stuffing, SYNC / EOP, HS / FS / LS). Only what needs Gowin's primitives
  stays Verilog (`softphy_io.v`). The two clocks are related and cross with `cdc(..., mode: :related)`, never relying
  on a hold on the edge they share (the dividers may start 2.1 ns apart). `test/softphy/run.sh` compares the PHY at
  the pins and the UTMI with the hand-written one of 0.3.x, the dividers' skew included: no difference. The FM radio
  on it needs Gowin place 3 and atomvm_tang25k_hls 0.3.0's smaller application pack (#45).
- The control transfer as a plain function, `EHLS.USBHost.Ctrl.ctrl_transfer(req, hw)`, in place of the loop
  instance (elixir-hls removes loop instances); C inside the driver's C on the board. On the board (FM radio) a
  control transfer takes 11.8 ms and a tune 474 ms, against 9.2 ms and 448 ms with 0.3.1's loop instance (#35).
- `HW` reads and writes registers by name, `runtime().reg_read(:hw_kernels.reg(@package, reg))`, without a cache of
  their numbers: elixir_hls 0.3.0 resolves them in the build (elixir-hls-dev#250).
- Control transfers: a repeated IN packet (its DATA toggle not the expected one) counts with the errors, 3 in a row,
  then the transfer is tried again as after errors; a device that keeps repeating no longer holds the driver for
  ever. The status IN of an OUT is done only on a zero-length DATA1 (#14).

## 0.3.1 (2026-12-19)

Needs elixir_hls 0.2.1.

- The commands and their answers cross between :sys and the ULPI clock as snapshots, not event FIFOs; with
  elixir_hls 0.2.1's snapshot as a handshake the host alone takes about 2,700 LUTs and 2,900 registers
  instead of 4,400 and 6,000 (#38).

## 0.3.0 (2026-12-15)

Needs elixir_hls 0.2. The host written in elixir-hls, with no Python and no hand-written RTL but the soft PHY's.

- `EHLS.USBHost` replaces usbh.py and the hand-written RTL: the host's blocks written in elixir-hls (#11).
- The C driver in Elixir, `EHLS.USBHost.Driver` (#13); the control transfer as one loop instance, one NIF call per
  transfer (#16); the driver and its hardware access (`usb_host_hw.ex`) as C on the board, `use EHLS, on: :nif` (#18), with its own slice,
  `slice_ms: 20` (#20).
- The Python host removed from main (kept at the tag `python-reference`) (#23); the Verilog of the blocks and the
  bench from `mix ehls.verilog` (#25, #26).
- The hand-written Verilog of the host's blocks and its cycle-by-cycle comparisons (test/sim/) removed from main
  (kept at the tag v0.2.0) (#29).
- The soft PHY again, `phy: "soft"` in the build's block options (#21): its Verilog placed by the package
  (`verilog/1`, needs elixir_hls with Verilog modules in packages), its link `EHLS.USBHost.UTMILink` in elixir-hls
  in place of `utmi_host_link.v`. The PHY's own Verilog (gateware/rtl/softphy/) is unchanged.

## 0.2.0 (2026-12-12)

The last host in Python with hand-written RTL, with the soft PHY (`phy: "soft"`), on the branch release-0.2.

## 0.1.0 (2026-11-20)

The first release.
