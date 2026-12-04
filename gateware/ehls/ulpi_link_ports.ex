defmodule EHLS.USBHost.ULPILink.Ports do
  @moduledoc false
  # The ports of the ULPI link (ulpi_link.ex) as value endpoints: the pads (I/O buffers outside) and the
  # rest of the USB host, all on the 60 MHz ULPI clock. Only for generating the link (gen_ulpi_link.sh).
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1, dir_i: 1, nxt_i: 1, data_i: 8,
           reg_req: 1, reg_we: 1, reg_addr: 6, reg_wdata: 8,
           tx_valid: 1, tx_data: 8, tx_last: 1]
  @outputs [data_o: 8, data_oe: 1, stp_o: 1, reg_done: 1, reg_rdata: 8,
            tx_ack: 1, tx_done: 1, tx_abort: 1,
            rxcmd: 8, rx_active: 1, rx_data: 8, rx_valid: 1, rx_end: 1, rx_err: 1, dbg: 16]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "ulpi_link"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
