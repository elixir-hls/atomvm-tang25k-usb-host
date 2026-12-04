Simulations of the host's links: `sh test/sim/run.sh` (iverilog 12): the UTMI link, and the ULPI
link written in elixir-hls against the hand-written one (`tb_ulpi_link_compare.v`). `usb_device.sv`,
`usb_sie.sv`, `usb_descriptor_rom.sv` (the device on the other end) are from
[ciniml/fpga_samples](https://github.com/ciniml/fpga_samples) (commit abbbde4, rtl/usb, Veryl 0.22.1
output), Boost Software License 1.0 (LICENSE_1_0.txt).
