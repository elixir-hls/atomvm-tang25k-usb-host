defmodule EHLS.USBHost.Bufs do
  @moduledoc """
  The packet buffers between the CPU and the transaction engine in elixir-hls. `gateware/ehls/usb_bufs.ex` places
  the step on the ports of `usb_bufs.v`, and the test bench compares the two cycle by cycle.

  Two memories of 512 bytes shared with the CPU (the package's `tx_buf` and `rx_buf`): TX, which the CPU writes in
  32-bit words and the engine reads a byte at a time, and RX, which the engine writes a byte at a time and the
  CPU reads in words. The engine's side is one step on the ULPI clock, a domain without a reset (the memories
  keep what they hold, as the hand-written ones): the byte of TX at `tx_raddr` comes out one clock later, read
  at `tx_addr`, a field of the state as a memory read is; RX takes `rx_wbyte` at `rx_waddr` at the clock
  `rx_we` is 1.
  """
  use EHLS, blocks: [EHLS.USBHost]

  defhls step({tx_raddr, rx_we, rx_waddr, rx_wbyte} :: {u9, u1, u9, u8},
              {tx_addr, tx, rx} :: {u9, tuple(u8, 512), tuple(u8, 512)}) ::
          {u8, {u9, tuple(u8, 512), tuple(u8, 512)}} do
    rx2 = if rx_we == 1, do: put_elem(rx, rx_waddr, rx_wbyte), else: rx
    {elem(tx, tx_addr), {tx_raddr, tx, rx2}}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires ----

  # the CPU's transaction's offset (cpu_off) added to both addresses: where its OUT data starts in TX and where
  # its IN data goes in RX, modulo 512 (bulk IN's bytes go to its own banks, not to RX)
  defhls at_offset({tx_raddr, rx_we, rx_waddr, rx_wbyte, off} :: {u9, u1, u9, u8, u9}) :: {u9, u1, u9, u8},
         do: {(tx_raddr + off) &&& 0x1FF, rx_we, (rx_waddr + off) &&& 0x1FF, rx_wbyte}

  definstance bufs, on: :fpga do
    # (no reset: the memories and the read address keep what they hold, as the hand-written buffers)
    clock_domain(:ulpi_mem, clock: :ulpi_clk)

    {input(:buf_tx_raddr, clock: :ulpi_mem), input(:cpu_rx_we, clock: :ulpi_mem), input(:rx_waddr, clock: :ulpi_mem),
     input(:rx_wbyte, clock: :ulpi_mem), input(:cpu_off, clock: :ulpi_mem)}
    |> to_clocked(:ulpi_mem)
    |> at_offset()
    |> transform({0, Tuple.duplicate(0, 512), Tuple.duplicate(0, 512)}, &step/2,
         output: :comb, memory: [tx: :tx_buf, rx: :rx_buf])
    |> output(:buf_tx_rbyte)
  end
end
