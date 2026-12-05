defmodule EHLS.USBHost.BulkIn.Ports do
  @moduledoc false
  # The ports of the bulk IN engine (usb_bulk_in.ex) as value endpoints, those of usb_bulk_in.v, all on the
  # ULPI clock. Only for generating the module.
  @behaviour EHLS.Blocks

  @inputs [clk: 1, rst: 1, en: 1, init_toggle: 1, addr: 7, endp: 4, nak_gap: 16,
           xgo: 1, xdone: 1, xpid: 8, xflags: 6, xlen: 10, rx_we: 1, rx_waddr: 9, rx_wbyte: 8, m_ready: 1]
  @outputs [xreq: 1, m_valid: 1, m_data: 8, pkts: 32, naks: 32, errs: 16, dups: 16, toggle: 1]

  @impl true
  def soc, do: :litex
  @impl true
  def blocks, do: %{}
  @impl true
  def peripherals, do: []
  @impl true
  def gateware, do: "usb_bulk_in"

  @impl true
  def level_ports(_options) do
    for {dir, ports} <- [in: @inputs, out: @outputs], {name, width} <- ports, into: %{},
      do: {name, %{direction: dir, width: width, ports: [name]}}
  end

  @doc false
  def ports, do: [inputs: @inputs, outputs: @outputs]
end
