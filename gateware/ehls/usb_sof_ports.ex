defmodule EHLS.USBHost.SOF.Ports do
  @moduledoc false
  # The ports of the SOF generator (usb_sof.ex) as value endpoints, those of usb_sof.v, all on the ULPI clock.
  # Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1, en: 1, frame_load: 1, frame_init: 11, uframe_cyc: 16,
           tx_ack: 1, tx_done: 1, tx_abort: 1]
  @outputs [tx_valid: 1, tx_data: 8, tx_last: 1, frame: 11, uframe: 3, sof_pulse: 1,
            uf_timer: 16, sent: 16, missed: 16]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_sof"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
