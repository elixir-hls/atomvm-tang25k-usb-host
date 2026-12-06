defmodule DriverTest do
  # EHLS.USBHost.Driver on FakeUSB: the bus reset's register steps, control transfers through the package's
  # registers, enumeration through a hub
  use ExUnit.Case, async: false
  import Bitwise
  alias EHLS.USBHost.Driver

  @rtlsdr_desc <<18, 1, 0, 2, 0, 0, 0, 64, 0xDA, 0x0B, 0x38, 0x28, 0, 1, 1, 2, 3, 1>>
  @rtlsdr_cfg <<9, 2, 34, 0, 2, 1, 4, 0x80, 250>> <> :binary.copy(<<0xAB>>, 25)
  @speaker_desc <<18, 1, 0, 2, 0, 0, 0, 8, 0x8C, 0x0D, 0x14, 0x00, 0, 1, 1, 2, 0, 1>>
  @speaker_cfg <<9, 2, 100, 0, 3, 1, 0, 0x80, 50>> <> :binary.copy(<<0xCD>>, 91)

  defp start(root) do
    fake = FakeUSB.start(root)
    :persistent_term.put(FakeHW, fake)
    {:ok, drv} = GenServer.start_link(Driver, hw: FakeHW)
    {fake, drv}
  end

  test "the bus reset: VBUS on, the circuit's reset, SOF running" do
    {_fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    assert GenServer.call(drv, :bus_reset) == :ok
  end

  test "a device alone: enumerated at address 1, its descriptor" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    assert GenServer.call(drv, :enumerate) == {:ok, 1, @rtlsdr_desc}
    # SET_ADDRESS 1 and SET_CONFIGURATION 1 went out
    xacts = FakeUSB.log(fake)
    assert Enum.any?(xacts, &match?({0, 1, _, 8, 0, 0}, &1))
  end

  test "behind a hub: the high-speed device at 2, the full-speed one at 3 with split transactions" do
    {fake, drv} =
      start({:hub, %{1 => %{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg},
                     2 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    assert GenServer.call(drv, :enumerate) == {:ok, 2, @rtlsdr_desc}

    # the full-speed device's transactions as splits to the hub's port 2, those to the others not
    xacts = FakeUSB.log(fake)
    to3 = for {_, 3, _, _, _, split} <- xacts, do: split
    assert to3 != [] and Enum.all?(to3, &(Bitwise.band(&1, 1) == 1 and Bitwise.band(&1 >>> 11, 0x7F) == 2))
    to2 = for {_, 2, _, _, _, split} <- xacts, do: split
    assert to2 != [] and Enum.all?(to2, &(&1 == 0))

    # control transfers by address after it, as the RTL-SDR library does
    assert {:ok, @rtlsdr_desc} == GenServer.call(drv, {:ctrl_in, 2, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
    assert {:ok, @speaker_desc} == GenServer.call(drv, {:ctrl_in, 3, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "a request the device stalls: -EPIPE in the data stage" do
    {_fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 1, _} = GenServer.call(drv, :enumerate)
    assert {:error, {-32, 2, 0x1E}} == GenServer.call(drv, {:ctrl_in, 1, <<0x80, 6, 0, 3, 0, 0, 4, 0>>, 4})
  end

  test "nobody at the address: the engine's timeouts, -EIO after the tries" do
    {_fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    assert {:error, {-5, 1, 0}} == GenServer.call(drv, {:ctrl_in, 9, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "an OUT transfer with data" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 1, _} = GenServer.call(drv, :enumerate)
    assert :ok == GenServer.call(drv, {:ctrl_out, 1, <<0x40, 0x10, 0, 0, 0, 0, 3, 0>>, <<1, 2, 3>>})
    assert Agent.get(fake, & &1.eps.root.out) == <<1, 2, 3>>
  end

  test "a hub with no high-speed device: the last step tried (36: the full-speed one enumerated)" do
    {_fake, drv} = start({:hub, %{3 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})
    :ok = GenServer.call(drv, :bus_reset)
    assert GenServer.call(drv, :enumerate) == {:error, 36}
  end

  test "bad arguments: badarg in the caller, the driver goes on with its routes" do
    {_fake, drv} =
      start({:hub, %{1 => %{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg},
                     2 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 2, _} = GenServer.call(drv, :enumerate)
    assert GenServer.call(drv, {:ctrl_in, 2, <<0x80, 6>>, 18}) == :badarg
    assert GenServer.call(drv, {:ctrl_in, 2, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 300}) == :badarg
    assert GenServer.call(drv, {:ctrl_in, :two, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18}) == :badarg
    assert GenServer.call(drv, {:ctrl_out, 2, <<0x40, 0, 0, 0, 0, 0, 0, 0>>, ~c"ab"}) == :badarg
    assert GenServer.call(drv, {:bulk_in_start, :two, 1, true}) == :badarg
    assert {:ok, @speaker_desc} == GenServer.call(drv, {:ctrl_in, 3, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "a device that NAKs with SOF stopped: the 500 ms deadline still ends the transfer (-EAGAIN)" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 1, _} = GenServer.call(drv, :enumerate)
    Agent.update(fake, &%{&1 | sof: false, nak: true, log: []})
    assert {:error, {-11, 1, 0x5A}} == GenServer.call(drv, {:ctrl_in, 1, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
    # each transaction costs the fake at least two microframes of its clock: a few thousand at most
    assert length(FakeUSB.log(fake)) < 3000
  end

  test "a device that NAKs with SOF running: 500 ms of microframes before -EAGAIN, not fewer" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 1, _} = GenServer.call(drv, :enumerate)
    Agent.update(fake, &%{&1 | nak: true})
    t0 = Agent.get(fake, & &1.ms)
    assert {:error, {-11, 1, 0x5A}} == GenServer.call(drv, {:ctrl_in, 1, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
    # the fake's time in microframes: 4000 for 500 ms
    elapsed = Agent.get(fake, & &1.ms) - t0
    assert elapsed >= 4000 and elapsed < 4400
  end

  test "complete-splits answered NYET, microframes passing: the retries go out and the transfer ends" do
    {fake, drv} =
      start({:hub, %{1 => %{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg},
                     2 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 2, _} = GenServer.call(drv, :enumerate)
    Agent.update(fake, &%{&1 | nyet: 3})
    assert {:ok, @speaker_desc} == GenServer.call(drv, {:ctrl_in, 3, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
    assert Agent.get(fake, & &1.nyet) == 0
  end

  test "a full-speed device with a 32-byte EP0 behind the hub: enumerated at 3 (EP0's size from the first 8 bytes)" do
    desc32 = <<18, 1, 0, 2, 0, 0, 0, 32, 0x8C, 0x0D, 0x14, 0x00, 0, 1, 1, 2, 0, 1>>

    {_fake, drv} =
      start({:hub, %{1 => %{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg},
                     2 => %{speed: :full, desc: desc32, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 2, _} = GenServer.call(drv, :enumerate)
    assert {:ok, desc32} == GenServer.call(drv, {:ctrl_in, 3, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "the microframe count standing still after a NYET (no ULPI clock): -ETIMEDOUT, not a wait without end" do
    {fake, drv} =
      start({:hub, %{1 => %{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg},
                     2 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 2, _} = GenServer.call(drv, :enumerate)
    Agent.update(fake, &%{&1 | nyet: 1, frozen: true, frozen_at: &1.ms})
    assert {:error, {-116, 1, 0}} == GenServer.call(drv, {:ctrl_in, 3, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "a pause of the CPU longer than 16 bits of microframes (8.2 s) with a NAK pending: -EAGAIN" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 1, _} = GenServer.call(drv, :enumerate)
    Agent.update(fake, &%{&1 | script: [{:nak, 65536}, {:nak, 0}]})
    assert {:error, {-11, 1, 0x5A}} == GenServer.call(drv, {:ctrl_in, 1, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "the engine never finishing: -ETIMEDOUT with the stage and the last PID" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 1, _} = GenServer.call(drv, :enumerate)
    # SETUP answered (ACK), the data stage's IN never
    Agent.update(fake, &%{&1 | hang: 1})
    assert {:error, {-116, 2, 0xD2}} == GenServer.call(drv, {:ctrl_in, 1, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "two full-speed devices and no high-speed one: step 15, as the second port's reset left it" do
    {_fake, drv} =
      start({:hub, %{1 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg},
                     2 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    assert GenServer.call(drv, :enumerate) == {:error, 15}
  end

  test "an address masked to 7 bits, for the route as for the bus (131 is 3)" do
    {_fake, drv} =
      start({:hub, %{1 => %{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg},
                     2 => %{speed: :full, desc: @speaker_desc, cfg: @speaker_cfg}}})

    :ok = GenServer.call(drv, :bus_reset)
    {:ok, 2, _} = GenServer.call(drv, :enumerate)
    assert {:ok, @speaker_desc} == GenServer.call(drv, {:ctrl_in, 131, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18})
  end

  test "debug and bulk_in_stats: the tuples :usb_host has always given" do
    {_fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, :bus_reset)
    {_link, sof, _xfer, phy, _rxcmd} = GenServer.call(drv, :debug)
    # Function Control in high speed, OTG Control with VBUS on; SOF counting
    assert (phy &&& 0xFF) == 0x40 and (phy >>> 16 &&& 0xFF) == 0x26
    assert sof >>> 16 > 0
    assert {0, 0, 0} == GenServer.call(drv, :bulk_in_stats)
  end

  test "bulk IN: the fields, then en; values from 2^27 up" do
    {fake, drv} = start(%{speed: :high, desc: @rtlsdr_desc, cfg: @rtlsdr_cfg})
    :ok = GenServer.call(drv, {:bulk_in_start, 2, 1, false})
    cfg = Agent.get(fake, & &1.regs.bulk_ctrl)
    assert cfg == (1 ||| 1 <<< 4 ||| 2 <<< 8 ||| 6000 <<< 16)
    assert cfg >= 1 <<< 27
    :ok = GenServer.call(drv, :bulk_in_stop)
    assert Agent.get(fake, & &1.regs.bulk_ctrl) == cfg - 1
    # DATA1 first only for true
    :ok = GenServer.call(drv, {:bulk_in_start, 2, 1, :yes})
    assert (Agent.get(fake, & &1.regs.bulk_ctrl) &&& 2) == 0
  end
end
