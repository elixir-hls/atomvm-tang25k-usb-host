defmodule EHLS.USBHost.Bufs.Package do
  @moduledoc false
  # The packet buffers as memories the CPU shares with the circuit of usb_bufs.ex: TX written by the CPU and read
  # by the circuit, RX the other way, 512 bytes each, the CPU's 32-bit words holding four bytes little-endian.
  @behaviour EHLS.Blocks

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_bufs"
  @impl true
  def circuits, do: [EHLS.USBHost.Bufs.Compare]
  @impl true
  def endpoints(_options), do: %{tx_buf: {:memory, :w, :u8, 512}, rx_buf: {:memory, :r, :u8, 512}}
  # each memory's CPU port as usb_bufs.v names it (word address, data, byte enables: any writes the word), for the
  # module mix ehls.verilog writes
  @impl true
  def memory_ports(_options), do: %{tx_buf: %{adr: "tx_waddr", dat_w: "tx_wdata", we: "tx_we"},
                                    rx_buf: %{adr: "rx_raddr", dat_r: "rx_rdata"}}
end

defmodule EHLS.USBHost.Bufs.Ports do
  @moduledoc false
  # The ULPI side of usb_bufs.v as value endpoints (on the ULPI clock); its CPU side is the memories' word ports
  # (EHLS.USBHost.Bufs.Package.memory_ports/1). Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [ulpi_clk: 1, tx_raddr: 9, rx_we: 1, rx_waddr: 9, rx_wbyte: 8]
  @outputs [tx_rbyte: 8]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_bufs_ulpi"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end
end
