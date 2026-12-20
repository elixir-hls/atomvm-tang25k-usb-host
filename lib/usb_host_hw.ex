defmodule EHLS.USBHost.HW do
  @moduledoc false
  # The package EHLS.USBHost from the CPU: its registers (usbh_*) and packet buffers (tx_buf, rx_buf) by name,
  # through the runtime of the build (`:hw_kernels`, AtomVM's hwstream). EHLS.USBHost.Driver takes the module, so
  # that a test can give it another with the same functions.
  #
  # The buffers are written and read in whole 32-bit words (offsets and lengths multiples of 4): a write is padded
  # with zeros to its word.
  #
  # As C on the board (use EHLS, on: :nif), like the driver: called from the driver's C, its runtime's NIFs directly.

  use EHLS, on: :nif
  @compile {:no_warn_undefined, :hw_kernels}
  @package :usbh

  # a register by name: in the C the build gives its number (elixir-hls-dev#250), nothing kept here
  def read(reg), do: runtime().reg_read(:hw_kernels.reg(@package, reg))

  def write(reg, value), do: runtime().reg_write(:hw_kernels.reg(@package, reg), value)

  def tx_write(offset, data) do
    pad = rem(4 - rem(byte_size(data), 4), 4)
    runtime().memory_write(memory(:tx_buf), offset, <<data::binary, 0::size(pad * 8)>>)
  end

  def rx_read(_offset, 0), do: <<>>

  def rx_read(offset, count) do
    words = div(count + 3, 4) * 4
    binary_part(runtime().memory_read(memory(:rx_buf), offset, words), 0, count)
  end

  def sleep_ms(ms), do: :timer.sleep(ms)

  def now_ms, do: :erlang.monotonic_time(:millisecond)

  defp memory(name), do: index(:memory, name)

  # a buffer's number in the runtime, looked up by name once per process (a lookup costs about a millisecond on the
  # board, more than the access; the build does not give memories' numbers yet)
  defp index(kind, name) do
    case :erlang.get({__MODULE__, kind, name}) do
      :undefined ->
        i = lookup(kind, name)
        :erlang.put({__MODULE__, kind, name}, i)
        i

      i ->
        i
    end
  end

  defp lookup(:memory, name) do
    {index, _width, _signed, _depth, _writable} = :hw_kernels.memory(@package, name)
    index
  end

  defp runtime, do: :hw_kernels.runtime()
end
