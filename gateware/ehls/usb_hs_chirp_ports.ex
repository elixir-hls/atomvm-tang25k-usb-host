defmodule EHLS.USBHost.HSChirp.Ports do
  @moduledoc false
  # The ports of the HS chirp (usb_hs_chirp.ex) as value endpoints, those of usb_hs_chirp.v, all on the ULPI
  # clock. Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1, arm: 1, linestate: 2, seg_len: 16, min_pairs: 3,
           tx_ack: 1, tx_done: 1, tx_abort: 1]
  @outputs [tx_valid: 1, tx_data: 8, tx_last: 1, fires: 8, k_seen: 1, aborted: 1, busy: 1]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_hs_chirp"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
