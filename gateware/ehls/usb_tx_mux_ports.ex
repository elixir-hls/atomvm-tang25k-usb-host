defmodule EHLS.USBHost.TxMux.Ports do
  @moduledoc false
  # The ports of the transmit mux (usb_tx_mux.ex) as value endpoints, those of usb_tx_mux.v, all on the ULPI
  # clock. Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1, s_valid: 3, s_data: 24, s_last: 3, tx_ack: 1, tx_done: 1, tx_abort: 1]
  @outputs [tx_valid: 1, tx_data: 8, tx_last: 1, s_ack: 3, s_done: 3, s_abort: 3]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_tx_mux"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
