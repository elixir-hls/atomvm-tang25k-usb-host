defmodule EHLS.USBHost.Xact.Ports do
  @moduledoc false
  # The ports of the transaction engine (usb_xact.ex) as value endpoints, those of usb_xact.v, all on the ULPI
  # clock. Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1, start: 1, kind: 2, addr: 7, endp: 4, data1: 1, len: 10, split: 23,
           sof_en: 1, uf_timer: 16, tx_ack: 1, tx_done: 1, tx_abort: 1,
           rx_active: 1, rx_valid: 1, rx_data: 8, rx_end: 1, rx_err: 1, buf_tx_rbyte: 8]
  @outputs [tx_valid: 1, tx_data: 8, tx_last: 1, buf_tx_raddr: 9, busy: 1,
            buf_rx_we: 1, buf_rx_waddr: 9, buf_rx_wbyte: 8, done: 1, pid: 8, rx_len: 10, flags: 6, count: 16]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_xact"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
