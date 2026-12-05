defmodule EHLS.USBHost.TxMux do
  @moduledoc """
  Shares the ULPI link's transmit port between the packet sources, in elixir-hls on the ULPI clock: the ports
  of `usb_tx_mux.v`; the test bench compares the two cycle by cycle.

  Priority at packet boundaries only: 0 = chirp, 1 = SOF, 2 = transactions. Once a source's first byte (the
  TXCMD) is taken, it owns the port until `tx_done` / `tx_abort`. The sources come packed: `s_valid`,
  `s_last`, `s_ack`, `s_done`, `s_abort` one bit each, `s_data` one byte each, source 0 lowest. Everything
  to the link and back is combinational (`output: :comb`); the state is the owner, 3 = none.
  """
  use EHLS, blocks: [EHLS.USBHost.TxMux.Ports]

  @none 3

  defhls bit(word :: u3, i :: u2) :: u1, do: (word >>> i) &&& 1

  # `b` on line `i` of three (`b <<< i`; <<< takes constant amounts)
  defhls line(b :: u1, i :: u2) :: u3 do
    cond do
      i == 0 -> b
      i == 1 -> b <<< 1
      i == 2 -> b <<< 2
      true -> 0
    end
  end

  defhls mux({s_valid, s_data, s_last, tx_ack, tx_done, tx_abort} :: {u3, u24, u3, u1, u1, u1},
             owner :: u2) :: {{u1, u8, u1, u3, u3, u3}, u2} do
    pick =
      cond do
        bit(s_valid, 0) == 1 -> 0
        bit(s_valid, 1) == 1 -> 1
        bit(s_valid, 2) == 1 -> 2
        true -> @none
      end

    sel = if owner != @none, do: owner, else: pick

    {tx_valid, tx_data, tx_last, s_ack} =
      if sel == @none do
        {0, 0, 0, 0}
      else
        {bit(s_valid, sel), (s_data >>> (sel * 8)) &&& 0xFF, bit(s_last, sel), line(tx_ack, sel)}
      end

    {s_done, s_abort} = if owner == @none, do: {0, 0}, else: {line(tx_done, owner), line(tx_abort, owner)}

    next =
      cond do
        tx_done == 1 or tx_abort == 1 -> @none
        tx_ack == 1 and owner == @none -> pick
        true -> owner
      end

    {{tx_valid, tx_data, tx_last, s_ack, s_done, s_abort}, next}
  end

  definstance usb_tx_mux, on: :fpga do
    clock_domain(:ulpi, clock: :clk, reset: :rst)

    {input(:s_valid, clock: :ulpi), input(:s_data, clock: :ulpi), input(:s_last, clock: :ulpi),
     input(:tx_ack, clock: :ulpi), input(:tx_done, clock: :ulpi), input(:tx_abort, clock: :ulpi)}
    |> to_clocked(:ulpi)
    |> transform(@none, &mux/2, output: :comb)
    |> output([:tx_valid, :tx_data, :tx_last, :s_ack, :s_done, :s_abort])
  end
end
