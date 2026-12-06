defmodule CtrlRunner do
  @moduledoc false
  # Runs EHLS.USBHost.Ctrl.ctrl_step as the driver's process would: a request, then each transaction to the
  # device model and its answer back, a microframe (tick) every 8 transactions and while the step waits.

  alias EHLS.USBHost.Ctrl

  @idle {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}
  @per_tick 8
  @limit 200_000

  # dir :in | :out; setup the 8 bytes; out_data an OUT's data stage; route {mps0, hub, port, ls}
  def run(dev, dir, addr, setup, len, route, out_data \\ <<>>) do
    tx = setup <> out_data <> :binary.copy(<<0>>, 512 - 8 - byte_size(out_data))
    rx = :binary.copy(<<0>>, 512)
    d = if dir == :in, do: 1, else: 0
    {action, state} = Ctrl.ctrl_step({{1, d, addr, len, 0, 0, 0}, route}, @idle)
    loop(action, state, dev, tx, rx, route, 0, [])
  end

  defp loop(_action, _state, _dev, _tx, _rx, _route, n, _xs) when n > @limit, do: raise("no end")

  defp loop({act, xact, reply}, state, dev, tx, rx, route, n, xs) do
    case act do
      2 ->
        {status, count, stage, last_pid, last_flags, naks, errors} = reply
        %{status: status, count: count, stage: stage, last_pid: last_pid, last_flags: last_flags, naks: naks,
          errors: errors, data: binary_part(rx, 0, min(count, 512)), dev: dev, xacts: Enum.reverse(xs),
          state: state}

      1 ->
        {_kind, _addr, _data1, _len, off, _split} = xact
        {{pid, flags, rx_len}, bytes, dev} = USBDeviceModel.answer(dev, xact, tx)
        rx = put(rx, off, bytes)
        {action, state} = tick(state, route, n)
        {action2, state} =
          case action do
            {0, _, _} -> Ctrl.ctrl_step({{2, 0, 0, 0, pid, flags, rx_len}, route}, state)
            other -> raise "an action at a tick while a transaction is out: #{inspect(other)}"
          end

        loop(action2, state, dev, tx, rx, route, n + 1, [xact | xs])

      0 ->
        # waiting (a complete-split at the next microframe)
        {action, state} = Ctrl.ctrl_step({{3, 0, 0, 1, 0, 0, 0}, route}, state)
        loop(action, state, dev, tx, rx, route, n + 1, xs)
    end
  end

  defp tick(state, route, n) do
    if rem(n, @per_tick) == @per_tick - 1,
      do: Ctrl.ctrl_step({{3, 0, 0, 1, 0, 0, 0}, route}, state),
      else: {{0, {0, 0, 0, 0, 0, 0}, {0, 0, 0, 0, 0, 0, 0}}, state}
  end

  defp put(rx, _off, <<>>), do: rx

  defp put(rx, off, <<b, rest::binary>>) do
    o = rem(off, 512)
    rx = binary_part(rx, 0, o) <> <<b>> <> binary_part(rx, o + 1, 512 - o - 1)
    put(rx, off + 1, rest)
  end
end
