defmodule EHLS.USBHost.Bufs do
  @moduledoc """
  The packet buffers between the CPU and the transaction engine in elixir-hls: the ports of `usb_bufs.v`; the
  test bench compares the two cycle by cycle.

  Two memories of 512 bytes shared with the CPU (`EHLS.USBHost.Bufs.Package`): TX, which the CPU writes in
  32-bit words and the engine reads a byte at a time, and RX, which the engine writes a byte at a time and the
  CPU reads in words. The engine's side is one step on the ULPI clock, a domain without a reset (the memories
  keep what they hold, as the hand-written ones): the byte of TX at `tx_raddr` comes out one clock later, read
  at `tx_addr`, a field of the state as a memory read is; RX takes `rx_wbyte` at `rx_waddr` at the clock
  `rx_we` is 1.
  """
  use EHLS, blocks: [EHLS.USBHost.Bufs.Package, EHLS.USBHost.Bufs.Ports]

  # i = {tx_raddr, rx_we, rx_waddr, rx_wbyte} (in the body: elixir-hls-dev#170)
  defhls step(i :: {u9, u1, u9, u8}, {tx_addr, tx, rx} :: {u9, tuple(u8, 512), tuple(u8, 512)}) ::
          {u8, {u9, tuple(u8, 512), tuple(u8, 512)}} do
    {tx_raddr, rx_we, rx_waddr, rx_wbyte} = i
    rx2 = if rx_we == 1, do: put_elem(rx, rx_waddr, rx_wbyte), else: rx
    {elem(tx, tx_addr), {tx_raddr, tx, rx2}}
  end

  definstance usb_bufs, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk)

    {input(:tx_raddr, clock: :ulpi), input(:rx_we, clock: :ulpi), input(:rx_waddr, clock: :ulpi),
     input(:rx_wbyte, clock: :ulpi)}
    |> to_clocked(:ulpi)
    |> transform({0, Tuple.duplicate(0, 512), Tuple.duplicate(0, 512)}, &step/2,
         output: :comb, memory: [tx: :tx_buf, rx: :rx_buf])
    |> output(:tx_rbyte)
  end
end
