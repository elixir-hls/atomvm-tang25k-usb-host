defmodule EHLS.USBHost.Bench do
  @moduledoc """
  How long the host's work takes on the board, printed line by line: an application calls `run/1` once the device
  at `addr` answers (the FM radio after opening the RTL-SDR), and the numbers go to the console.

      EHLS.USBHost.Bench.run(2)

  It reads the RTL2832U's register 0x0120 of block 0x0A as its control transfer (1 byte IN); another device needs
  another `setup`. Nothing is written to the device.
  """

  @compile {:no_warn_undefined, [:hw_kernels, :usb_host]}

  alias EHLS.USBHost.{Ctrl, HW}

  @ctrl_idle {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}

  def run(addr, setup \\ <<0xC0, 0, 0x20, 0x01, 0x0A, 0, 1, 0>>) do
    IO.puts("bench: ctrl_in -> #{inspect(:usb_host.ctrl_in(addr, setup, 1))}")
    time("10 control transfers (1 byte IN)", 10, fn -> :usb_host.ctrl_in(addr, setup, 1) end)
    time("50 ctrl_step (a request)", 50, fn -> Ctrl.ctrl_step({{1, 1, addr, 1, 0, 0, 0}, {0, 0, 0, 0}}, @ctrl_idle) end)
    time("100 driver calls (bulk_in_stats)", 100, fn -> :usb_host.bulk_in_stats() end)
    time("1000 HW.read(:uframe)", 1000, fn -> HW.read(:uframe) end)
    i = :hw_kernels.reg(:usbh, :uframe)
    rt = :hw_kernels.runtime()
    time("1000 reg_read (the index known)", 1000, fn -> rt.reg_read(i) end)
    time("1000 :hw_kernels.reg (a name to its index)", 1000, fn -> :hw_kernels.reg(:usbh, :uframe) end)
    time("1000 EHLS.wrap", 1000, fn -> EHLS.wrap(300, 8, false) end)
    time("1000 empty iterations", 1000, fn -> :ok end)
    :ok
  end

  defp time(what, n, f) do
    t0 = :erlang.monotonic_time(:microsecond)
    loop(n, f)
    us = :erlang.monotonic_time(:microsecond) - t0
    IO.puts("bench: #{what}: #{div(us, 1000)} ms, #{div(us, n)} us each")
  end

  defp loop(0, _f), do: :ok
  defp loop(n, f), do: (f.(); loop(n - 1, f))
end
