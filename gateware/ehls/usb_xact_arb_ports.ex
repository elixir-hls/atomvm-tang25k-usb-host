defmodule EHLS.USBHost.XactArb.Ports do
  @moduledoc false
  # The ports of the transaction arbiter (usb_xact_arb.ex) as value endpoints, those of usb_xact_arb.v, all
  # on the ULPI clock. Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1,
           cpu_start: 1, cpu_kind: 2, cpu_addr: 7, cpu_endp: 4, cpu_data1: 1, cpu_len: 10, cpu_split: 23,
           iso_req: 1, iso_addr: 7, iso_endp: 4, iso_len: 10, iso_split: 23,
           bulk_req: 1, bulk_addr: 7, bulk_endp: 4,
           x_busy: 1, x_done: 1, x_rx_we: 1]
  @outputs [x_start: 1, x_kind: 2, x_addr: 7, x_endp: 4, x_data1: 1, x_len: 10, x_split: 23,
            bulk_go: 1, iso_go: 1, iso_done: 1, x_from_iso: 1, cpu_done: 1, bulk_done: 1,
            cpu_rx_we: 1, bulk_rx_we: 1]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_xact_arb"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
