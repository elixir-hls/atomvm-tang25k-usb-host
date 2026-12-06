defmodule EHLS.USBHost.Driver do
  @moduledoc """
  The USB host's driver: one process that owns the package's registers and buffers, so that its callers
  (`:usb_host`) take turns. In it:

    * the bus reset around the package's circuit (VBUS on, the attach poll, the 200 ms debounce, the circuit's
      reset with the high-speed handshake, the recovery with SOF running, the retry with VBUS off after a reset
      without a chirp);
    * control transfers: `EHLS.USBHost.Ctrl.ctrl_step` run here (its events: the request, each transaction's
      answer, and the microframes from the SOF generator's count), its transactions written to the package;
    * enumeration (directly or behind a USB 2.0 hub) and the routes of the addresses;
    * the bulk IN engine's registers, `debug/0`.

  Errors are newlib's errno numbers, negative: -5 EIO, -11 EAGAIN, -32 EPIPE, -71 EPROTO, -116 ETIMEDOUT. A bus
  reset's: -1 the PHY does not answer, -2 VBUS did not stick, -3 no device chirp, -4 not in high speed, -5 no SOF,
  -6 the circuit's reset did not finish. enumerate/0's step: 1-6 the device (or hub) at address 1, 11-15 the hub's
  ports, 21-26 the high-speed device at 2, 31-36 the full / low-speed one at 3.
  """
  use GenServer
  import Bitwise
  alias EHLS.USBHost.Ctrl

  @eio -5
  @eagain -11
  @epipe -32
  @eproto -71
  @etimedout -116

  # PHY registers and values (USB3300)
  @func_ctrl 0x04
  @otg_ctrl 0x0A
  @usb_int_status 0x13
  @phy_debug 0x15
  @func_attach 0x45
  @func_hs 0x40
  @otg_drvvbus 0x26
  @otg_novbus 0x06

  @vbus_off_ms 300
  # the host's chirp: K/J phases of 3000 ULPI clocks (50 us), 3 pairs at least
  @chirp_seg 3000
  @chirp_pairs 3
  @attach_ms_max 100
  @quiet_ms_min 4
  @attach_debounce_ms 200
  @reset_us 15000
  @chirp_stop_us 400
  @recovery_ms 12

  @bulk_nak_gap 6000
  # a control transfer's data stage, as the API allows
  @ctrl_max 256

  @hub_addr 1
  @hs_addr 2
  @fs_addr 3
  @ctrl_idle {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}

  # ---- the API (lib/usb_host.erl calls these) ----

  def start_link(opts \\ []), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @doc "A request to the driver, started at the first one."
  def call(request) do
    if Process.whereis(__MODULE__) == nil do
      case GenServer.start(__MODULE__, [], name: __MODULE__) do
        {:ok, _} -> :ok
        {:error, {:already_started, _}} -> :ok
      end
    end

    case GenServer.call(__MODULE__, request, :infinity) do
      # bad arguments: badarg in the caller, as a NIF raises it (the driver and its routes stay)
      :badarg -> :erlang.error(:badarg)
      reply -> reply
    end
  end

  @impl true
  def init(opts) do
    {:ok, %{hw: Keyword.get(opts, :hw, EHLS.USBHost.HW), routes: %{}, dev_addr: @hub_addr, bulk_cfg: 0}}
  end

  @impl true
  def handle_call(:bus_reset, _from, s), do: {:reply, bus_reset(s), s}
  def handle_call(:phy_reset, _from, s), do: {:reply, phy_reset(s), s}

  def handle_call(:enumerate, _from, s) do
    {reply, s} = enumerate(s)
    {:reply, reply, s}
  end

  # arguments as the NIFs took them: integers (an address masked to 7 bits), binaries; else badarg in the caller
  def handle_call({:ctrl_in, addr, setup, len}, _from, s)
      when is_integer(addr) and is_binary(setup) and byte_size(setup) == 8 and is_integer(len) and len >= 0 and
             len <= @ctrl_max,
      do: {:reply, ctrl_in(s, addr &&& 0x7F, setup, len), s}

  def handle_call({:ctrl_out, addr, setup, data}, _from, s)
      when is_integer(addr) and is_binary(setup) and byte_size(setup) == 8 and is_binary(data) and
             byte_size(data) <= @ctrl_max do
    reply =
      case ctrl(s, :out, addr &&& 0x7F, setup, byte_size(data), data) do
        {:ok, n, _stage, _pid} when n == byte_size(data) -> :ok
        # fewer bytes taken than sent
        {:ok, n, stage, pid} -> {:error, {n, stage, pid}}
        error -> error
      end

    {:reply, reply, s}
  end

  def handle_call({:route, addr, route}, _from, s), do: {:reply, :ok, set_route(s, addr, route)}

  def handle_call({:bulk_in_start, addr, ep, data1_first}, _from, s) when is_integer(addr) and is_integer(ep) do
    # DATA1 first only for true, as the NIF had it
    cfg = if(data1_first == true, do: 2, else: 0) ||| (ep &&& 0xF) <<< 4 ||| (addr &&& 0x7F) <<< 8 ||| @bulk_nak_gap <<< 16
    # the fields first, then en (the engine takes them when en rises)
    s.hw.write(:bulk_ctrl, cfg)
    s.hw.write(:bulk_ctrl, cfg ||| 1)
    {:reply, :ok, %{s | bulk_cfg: cfg}}
  end

  def handle_call({op, _, _, _}, _from, s) when op in [:ctrl_in, :ctrl_out, :bulk_in_start],
    do: {:reply, :badarg, s}

  def handle_call(:bulk_in_stop, _from, s) do
    s.hw.write(:bulk_ctrl, s.bulk_cfg)
    {:reply, :ok, s}
  end

  def handle_call(:bulk_in_stats, _from, s) do
    {:reply,
     {s.hw.read(:bulk_pkts) &&& 0x7FFFFFF, s.hw.read(:bulk_naks) &&& 0x7FFFFFF, s.hw.read(:bulk_err) &&& 0xFFFF}, s}
  end

  def handle_call(:debug, _from, s) do
    phy = phy_byte(s, @func_ctrl) ||| phy_byte(s, 0x07) <<< 8 ||| phy_byte(s, @otg_ctrl) <<< 16

    {:reply,
     {s.hw.read(:link_dbg) &&& 0xFFFF, s.hw.read(:sof_stat) &&& 0x7FFFFFF, s.hw.read(:xfer_stat) >>> 5, phy,
      s.hw.read(:reg_stat) >>> 16 &&& 0xFF}, s}
  end

  # ---- the PHY's registers, through the package's reg_cmd / reg_stat ----
  #
  # (Loops here are recursions, not ranges: AtomVM's Enumerable.Range ignores the step, so 1..0//1 counts down.)

  defp phy_byte(s, reg) do
    case ulpi_read(s, reg) do
      {:ok, v} -> v
      :error -> 0xFF
    end
  end

  defp ulpi_access(s, addr, we, wdata) do
    s.hw.write(:reg_cmd, (addr &&& 0x3F) ||| we <<< 8 ||| (wdata &&& 0xFF) <<< 16)

    case poll(s, :reg_stat, 0x100, 2) do
      {:ok, st} -> {:ok, st &&& 0xFF}
      :timeout -> :error
    end
  end

  def ulpi_read(s, addr), do: ulpi_access(s, addr, 0, 0)

  def ulpi_write(s, addr, value) do
    case ulpi_access(s, addr, 1, value) do
      {:ok, _} -> :ok
      :error -> :error
    end
  end

  # a register read until it has the bit, for about ms milliseconds
  defp poll(s, reg, bit, ms), do: poll(s, reg, bit, s.hw.now_ms() + ms, 0)

  defp poll(s, reg, bit, deadline, n) do
    v = s.hw.read(reg)

    cond do
      (v &&& bit) != 0 -> {:ok, v}
      n > 16 and s.hw.now_ms() > deadline -> :timeout
      true -> poll(s, reg, bit, deadline, n + 1)
    end
  end

  # ---- the bus reset ----

  defp phy_reset(s) do
    s.hw.write(:ctrl, 1)
    s.hw.sleep_ms(1)
    s.hw.write(:ctrl, 0)
    s.hw.sleep_ms(10)
    :ok
  end

  defp sof_sent(s), do: s.hw.read(:sof_stat) >>> 16

  defp chirp_fields(s), do: s.hw.write(:chirp_ctrl, @chirp_pairs <<< 4 ||| @chirp_seg <<< 16)

  defp bus_reset(s) do
    case bus_reset_once(s) do
      -3 ->
        # no chirp: VBUS off for a while, then once more
        s.hw.write(:sof_ctrl, 0)
        ulpi_write(s, @otg_ctrl, @otg_novbus)
        s.hw.sleep_ms(@vbus_off_ms)
        result(bus_reset_once(s))

      r ->
        result(r)
    end
  end

  defp result(0), do: :ok
  defp result(r), do: {:error, r}

  defp bus_reset_once(s) do
    # 0. a quiet bus
    s.hw.write(:sof_ctrl, 0)
    chirp_fields(s)

    # 1. VBUS on, FS termination
    with :ok <- ulpi_write(s, @func_ctrl, @func_attach),
         :ok <- ulpi_write(s, @otg_ctrl, @otg_drvvbus),
         {:ok, otg} <- ulpi_read(s, @otg_ctrl) do
      if (otg &&& 0x20) == 0 do
        # DrvVbus did not stick
        -2
      else
        # 2. FS attach (J): observed, not required (a device left in HS shows SE0 here)
        attach(s, 0)
        s.hw.sleep_ms(@attach_debounce_ms)

        # 3-4. the circuit's bus reset: the chirp armed, SE0, the chirp disarmed, HS, SOF from frame 0
        fires0 = s.hw.read(:chirp_stat) &&& 0xFF
        s.hw.write(:reset_cmd, (@reset_us - @chirp_stop_us) ||| @chirp_stop_us <<< 16)

        if reset_done(s, div(@reset_us, 1000) + 10) do
          # 5. recovery with SOF running
          sent0 = sof_sent(s)
          s.hw.sleep_ms(@recovery_ms)
          chirp = s.hw.read(:chirp_stat)
          fires = ((chirp &&& 0xFF) - fires0) &&& 0xFF
          func = ulpi_read(s, @func_ctrl)
          ulpi_read(s, @usb_int_status)
          sent = (sof_sent(s) - sent0) &&& 0xFFFF

          cond do
            # no device chirp K (FS-only device, or none attached)
            fires == 0 -> -3
            func != {:ok, @func_hs} -> -4
            # SOF not running
            sent < @recovery_ms * 8 - 8 -> -5
            true -> 0
          end
        else
          -6
        end
      end
    else
      # the PHY does not answer
      _ -> -1
    end
  end

  defp attach(_s, ms) when ms >= @attach_ms_max, do: :ok

  defp attach(s, ms) do
    case ulpi_read(s, @phy_debug) do
      {:ok, v} when (v &&& 3) == 1 and ms >= @quiet_ms_min ->
        :ok

      _ ->
        s.hw.sleep_ms(1)
        attach(s, ms + 1)
    end
  end

  defp reset_done(s, ms) do
    cond do
      (s.hw.read(:reset_stat) &&& 1) == 1 -> true
      ms <= 0 -> false
      true ->
        s.hw.sleep_ms(1)
        reset_done(s, ms - 1)
    end
  end

  # ---- control transfers: ctrl_step in this process ----

  defp route(s, addr), do: Map.get(s.routes, addr, {0, 0, 0, 0})

  defp set_route(s, addr, route), do: %{s | routes: Map.put(s.routes, addr, route)}

  defp ctrl_in(s, addr, setup, len) do
    case ctrl(s, :in, addr, setup, len, <<>>) do
      {:ok, n, _stage, _pid} -> {:ok, s.hw.rx_read(0, min(n, len))}
      error -> error
    end
  end

  # {:ok, bytes, stage, pid} or {:error, {errno, stage, pid}}
  def ctrl(s, dir, addr, setup, len, data) do
    route = route(s, addr)
    s.hw.tx_write(0, setup <> data)
    d = if dir == :in, do: 1, else: 0
    {action, st} = Ctrl.ctrl_step({{1, d, addr, len, 0, 0, 0}, route}, @ctrl_idle)
    run(s, route, action, st, uframe(s))
  end

  defp run(_s, _route, {2, _xact, reply}, _st, _last) do
    {status, count, stage, last_pid, _flags, _naks, _errors} = reply

    case status do
      0 -> {:ok, count, stage, last_pid}
      1 -> {:error, {@eio, stage, last_pid}}
      2 -> {:error, {@eagain, stage, last_pid}}
      3 -> {:error, {@epipe, stage, last_pid}}
      _ -> {:error, {@eproto, stage, last_pid}}
    end
  end

  defp run(s, route, {1, {kind, addr, data1, len, off, split}, _}, st, last) do
    s.hw.write(:xfer_split, split)
    s.hw.write(:xfer_off, off)
    s.hw.write(:xfer_cmd, kind ||| data1 <<< 2 ||| (addr &&& 0x7F) <<< 8 ||| len <<< 16)

    case poll(s, :xfer_stat, 1, 2) do
      {:ok, x} ->
        # the microframes while it ran (no action from them: a transaction is out), then its answer
        {n, last} = elapsed(s, last)
        st = if n > 0, do: elem(uframes(route, st, n), 1), else: st
        answer = {2, 0, 0, 0, x >>> 8 &&& 0xFF, x >>> 16 &&& 0x3F, x >>> 22}
        {action, st} = Ctrl.ctrl_step({answer, route}, st)
        run(s, route, action, st, last)

      :timeout ->
        # the engine did not finish (no ULPI clock?): the stage and the last PID the step had
        timed_out(st)
    end
  end

  defp run(s, route, {0, _, _}, st, last) do
    # waiting for the next microframe (a complete-split after a NYET): all that passed, one event
    case wait_uframe(s, last, s.hw.now_ms() + 2) do
      {n, last} ->
        {action, st} = uframes(route, st, n)
        run(s, route, action, st, last)

      :timeout ->
        # the microframe count stands still: no ULPI clock
        timed_out(st)
    end
  end

  defp timed_out(st) do
    stage = elem(st, 0)
    {:error, {@etimedout, if(stage == 4, do: 2, else: stage), elem(st, 13)}}
  end

  # The step's time is the package's microframe count (uframe), counted on the ULPI clock whether SOF runs or not:
  # one source, read now and then, its difference since the last read given to the step as one event.
  defp uframe(s), do: s.hw.read(:uframe) &&& 0xFFFFFFFF

  # {microframes since last, the count now}
  defp elapsed(s, last) do
    now = uframe(s)
    {(now - last) &&& 0xFFFFFFFF, now}
  end

  # until a microframe has passed, or :timeout when the count stands still past the deadline (ms)
  defp wait_uframe(s, last, deadline) do
    # the time before the count: a count still standing after the deadline stood all that time (a pause of the
    # process between the two reads cannot make a moving count look still)
    late = s.hw.now_ms() > deadline

    case elapsed(s, last) do
      {0, _} -> if late, do: :timeout, else: wait_uframe(s, last, deadline)
      found -> found
    end
  end

  # n microframes passed (n >= 1), one event of the step
  # (at most 65535 in the event: past the NAK limit's 4000 anyway)
  defp uframes(route, st, n), do: Ctrl.ctrl_step({{3, 0, 0, min(n, 0xFFFF), 0, 0, 0}, route}, st)

  # ---- enumeration, directly or behind a USB 2.0 hub ----

  defp setup_pkt(bm, req, value, index, len), do: <<bm, req, value::little-16, index::little-16, len::little-16>>

  defp ctrl_in_raw(s, addr, setup, len) do
    case ctrl(s, :in, addr, setup, len, <<>>) do
      {:ok, n, _stage, _pid} -> {:ok, s.hw.rx_read(0, min(n, len))}
      {:error, {e, _, _}} -> {:error, e}
    end
  end

  defp ctrl_out_raw(s, addr, setup) do
    case ctrl(s, :out, addr, setup, 0, <<>>) do
      {:ok, _, _, _} -> :ok
      {:error, {e, _, _}} -> {:error, e}
    end
  end

  # the device at address 0 gets addr (the route of addr as at 0): {:ok, dev, cfg} or {:error, step}
  defp enumerate_at(s, addr, base, cfg_max) do
    # the first 8 bytes of the device descriptor: one packet whatever EP0's size; its byte 7 (EP0's size) is the
    # route's from then on, at address 0 and at addr
    with {_, {:ok, first}} when byte_size(first) == 8 <-
           {base + 1, ctrl_in_raw(s, 0, setup_pkt(0x80, 6, 0x0100, 0, 8), 8)},
         s = set_route(s, addr, put_elem(route(s, addr), 0, :binary.at(first, 7))),
         # no error check here: when only the status stage got lost, the device already moved to addr and the
         # retries at address 0 time out; the next step tells whether it answers there
         _ = ctrl_out_raw(s, 0, setup_pkt(0x00, 5, addr, 0, 0)),
         # TDSETADDR 2 ms, with margin (behind a hub)
         _ = s.hw.sleep_ms(10),
         {_, {:ok, dev}} when byte_size(dev) == 18 <-
           {base + 3, ctrl_in_raw(s, addr, setup_pkt(0x80, 6, 0x0100, 0, 18), 18)},
         {_, {:ok, <<_, _, total::little-16, _::binary>> = cfg9}} when byte_size(cfg9) == 9 <-
           {base + 4, ctrl_in_raw(s, addr, setup_pkt(0x80, 6, 0x0200, 0, 9), 9)},
         total = min(total, cfg_max),
         {_, {:ok, cfg}} when byte_size(cfg) >= 9 <-
           {base + 5, ctrl_in_raw(s, addr, setup_pkt(0x80, 6, 0x0200, 0, total), total)},
         {_, :ok} <- {base + 6, ctrl_out_raw(s, addr, setup_pkt(0x00, 9, :binary.at(cfg, 5), 0, 0))} do
      {:ok, dev, cfg}
    else
      {step, _} -> {:error, step}
    end
  end

  defp port_feature(s, hub, set, feature, port),
    do: ctrl_out_raw(s, hub, setup_pkt(0x23, if(set, do: 3, else: 1), feature, port, 0))

  # wPortStatus | wPortChange << 16
  defp port_status(s, hub, port) do
    case ctrl_in_raw(s, hub, setup_pkt(0xA3, 0, 0, port, 4), 4) do
      {:ok, <<st::little-16, ch::little-16>>} -> {:ok, st ||| ch <<< 16}
      {:ok, _} -> {:error, @eproto}
      error -> error
    end
  end

  # 0 full, 1 low, 2 high speed, or {:error, step}: 14 the reset, 15 the port not enabled
  defp hub_reset_port(s, hub, port) do
    if port_feature(s, hub, true, 4, port) != :ok do
      {:error, 14}
    else
      st = reset_wait(s, hub, port, 0, 0)
      port_feature(s, hub, false, 20, port)
      port_feature(s, hub, false, 16, port)

      case st do
        {:error, _} -> {:error, 14}
        st when (st &&& 2) == 0 -> {:error, 15}
        st ->
          # TRSTRCY (10 ms) with margin
          s.hw.sleep_ms(50)
          cond do
            (st &&& 0x400) != 0 -> 2
            (st &&& 0x200) != 0 -> 1
            true -> 0
          end
      end
    end
  end

  defp reset_wait(_s, _hub, _port, ms, st) when ms >= 200, do: st

  defp reset_wait(s, hub, port, ms, _st) do
    s.hw.sleep_ms(10)

    case port_status(s, hub, port) do
      {:ok, st} ->
        if (st &&& 0x10) == 0 and (st >>> 16 &&& 0x10) != 0, do: st, else: reset_wait(s, hub, port, ms + 10, st)

      error ->
        error
    end
  end

  defp hub_power(s, hub) do
    case ctrl_in_raw(s, hub, setup_pkt(0xA0, 6, 0x2900, 0, 16), 16) do
      {:ok, <<_, _, nports, _, _, pwr, _::binary>> = d} when byte_size(d) >= 7 ->
        nports = min(nports, 15)

        if power_ports(s, hub, 1, nports) do
          s.hw.sleep_ms(pwr * 2 + 100)
          {:ok, nports}
        else
          {:error, 12}
        end

      _ ->
        {:error, 11}
    end
  end

  defp power_ports(_s, _hub, p, nports) when p > nports, do: true
  defp power_ports(s, hub, p, nports), do: port_feature(s, hub, true, 8, p) == :ok and power_ports(s, hub, p + 1, nports)

  # the connected ports' map (bit p), or {:error, _}
  defp hub_connected(s, hub, nports), do: hub_connected(s, hub, 1, nports, 0)

  defp hub_connected(_s, _hub, p, nports, map) when p > nports, do: {:ok, map}

  defp hub_connected(s, hub, p, nports, map) do
    case port_status(s, hub, p) do
      {:ok, st} -> hub_connected(s, hub, p + 1, nports, if((st &&& 1) != 0, do: map ||| 1 <<< p, else: map))
      error -> error
    end
  end

  defp connections(s, nports, ms, prev) do
    case hub_connected(s, @hub_addr, nports) do
      {:ok, conn} when (conn != 0 and conn == prev) or ms >= 1000 -> {:ok, conn}
      {:ok, conn} ->
        s.hw.sleep_ms(100)
        connections(s, nports, ms + 100, conn)

      error ->
        error
    end
  end

  defp enumerate(s) do
    s = %{s | routes: %{}, dev_addr: @hub_addr}

    case enumerate_at(s, @hub_addr, 0, 64) do
      {:error, step} ->
        {{:error, step}, s}

      {:ok, dev, _cfg} ->
        s = set_route(s, @hub_addr, {:binary.at(dev, 7), 0, 0, 0})

        if :binary.at(dev, 4) != 0x09 do
          # not a hub: the device itself
          {{:ok, @hub_addr, dev}, s}
        else
          enumerate_hub(s, dev)
        end
    end
  end

  defp enumerate_hub(s, hub_dev) do
    <<_::binary-size(8), vid::little-16, pid::little-16, _::binary>> = hub_dev

    with {:ok, nports} <- hub_power(s, @hub_addr),
         {:ok, conn} <- connections(s, nports, 0, -1) do
      :io.format(~c"usb: hub ~4.16.0b:~4.16.0b, ~b ports, connected 0x~2.16.0b~n", [vid, pid, nports, conn])
      {found, step, s} = ports(s, nports, conn, 1, nil, nil, 13)
      s = set_route(s, 0, {0, 0, 0, 0})

      case found do
        {dev, _port} -> {{:ok, @hs_addr, dev}, %{s | dev_addr: @hs_addr}}
        # no high-speed device (no RTL-SDR): the last step tried
        nil -> {{:error, step}, s}
      end
    else
      {:error, step} when step in [11, 12] -> {{:error, step}, s}
      _ -> {{:error, 13}, s}
    end
  end

  # each connected port: the first high-speed device at address 2, the first full / low-speed one at 3 (its
  # configuration descriptor up to 510 bytes: the engine writes a packet's CRC after its data in rx_buf, modulo
  # 512). step: the last one tried.
  defp ports(s, nports, _conn, p, hs, _fs, step) when p > nports, do: {hs, step, s}

  defp ports(s, nports, conn, p, hs, fs, step) do
    if (conn &&& 1 <<< p) == 0 or (hs != nil and fs != nil) do
      ports(s, nports, conn, p + 1, hs, fs, step)
    else
      speed = hub_reset_port(s, @hub_addr, p)

      :io.format(~c"usb: hub port ~b: ~s~n", [
        p,
        case speed do
          2 -> ~c"high speed"
          1 -> ~c"low speed"
          0 -> ~c"full speed"
          _ -> ~c"reset failed"
        end
      ])

      cond do
        match?({:error, _}, speed) ->
          {:error, step} = speed
          ports(s, nports, conn, p + 1, hs, fs, step)

        speed == 2 and hs == nil ->
          s = set_route(s, 0, {0, 0, 0, 0})

          case enumerate_at(s, @hs_addr, 20, 64) do
            {:ok, dev, _cfg} ->
              s = set_route(s, @hs_addr, {:binary.at(dev, 7), 0, 0, 0})
              ports(s, nports, conn, p + 1, {dev, p}, fs, 26)

            {:error, step} ->
              ports(s, nports, conn, p + 1, hs, fs, step)
          end

        speed < 2 and fs == nil ->
          ls = if speed == 1, do: 1, else: 0
          # both address 0 and the new one go through the hub's TT from the start
          s = s |> set_route(0, {8, @hub_addr, p, ls}) |> set_route(@fs_addr, {8, @hub_addr, p, ls})

          case enumerate_at(s, @fs_addr, 30, 510) do
            {:ok, dev, _cfg} ->
              s = set_route(s, @fs_addr, {:binary.at(dev, 7), @hub_addr, p, ls})
              ports(s, nports, conn, p + 1, hs, {dev, p}, 36)

            {:error, step} ->
              :io.format(~c"usb: port ~b device failed at step ~b~n", [p, step])
              ports(s, nports, conn, p + 1, hs, fs, step)
          end

        true ->
          ports(s, nports, conn, p + 1, hs, fs, 15)
      end
    end
  end

end
