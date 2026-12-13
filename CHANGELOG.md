# Changelog

## 0.3.0 (unreleased)

Needs elixir_hls 0.2. The host written in elixir-hls, with no Python and no hand-written RTL on the USB3300.

- `EHLS.USBHost` replaces usbh.py and the hand-written RTL: the host's blocks written in elixir-hls (#11).
- The C driver in Elixir, `EHLS.USBHost.Driver` (#13); the control transfer as one loop instance, one NIF call per
  transfer (#16); the driver and its hardware access (`usb_host_hw.ex`) as C on the board, `use EHLS, on: :nif` (#18), with its own slice,
  `slice_ms: 20` (#20).
- The Python host removed from main (kept at the tag `python-reference`) (#23); the Verilog of the blocks and the
  bench from `mix ehls.verilog` (#25, #26).
- The hand-written Verilog of the host's blocks and its cycle-by-cycle comparisons (test/sim/) removed from main
  (kept at the tag v0.2.0) (#29).
- No soft PHY in this version (#21).

## 0.2.0 (2026-12-12)

The last host in Python with hand-written RTL, with the soft PHY (`phy: "soft"`), on the branch release-0.2.

## 0.1.0 (2026-11-20)

The first release.
