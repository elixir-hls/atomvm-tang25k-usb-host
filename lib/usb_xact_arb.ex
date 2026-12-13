defmodule EHLS.USBHost.XactArb do
  @moduledoc """
  Shares the transaction engine between the isochronous OUT engine, the CPU (one command at a time) and the
  bulk IN engine, in that order of priority, in elixir-hls on the ULPI clock: the ports of
  the hand-written `usb_xact_arb.v` it replaces (at the tag v0.2.0). The bulk engine keeps the bus busy
  otherwise. The owner of the running transaction gets its done pulse and its received bytes (CPU -> the
  RX buffer the CPU reads, bulk -> the bulk engine's banks).

  The CPU command (`cpu_start`, a pulse) is latched with its fields and waits as pending; the iso and bulk
  engines hold their request. Everything towards the engine is combinational (`output: :comb`). `rst`
  clears the owner and the pending command; the latched fields keep their values (`reset: false`, the reset
  an input of the step), as in the hand-written arbiter.
  """
  use EHLS, blocks: [EHLS.USBHost]

  @none 0
  @cpu 1
  @bulk 2
  @iso 3

  # cpu = {cpu_start, cpu_kind, cpu_addr, cpu_endp, cpu_data1, cpu_len, cpu_split}
  # iso = {iso_req, iso_addr, iso_endp, iso_len, iso_split}; bulk = {bulk_req, bulk_addr, bulk_endp}
  # x = {x_busy, x_done, x_rx_we}
  # s = {owner, cpu_pend, k, a, e, d1, n, sp}
  defhls arb({rst, cpu, iso, bulk, x} ::
               {u1, {u1, u2, u7, u4, u1, u10, u23}, {u1, u7, u4, u10, u23}, {u1, u7, u4}, {u1, u1, u1}},
             {owner, cpu_pend, k, a, e, d1, n, sp} :: {u2, u1, u2, u7, u4, u1, u10, u23}) ::
          {{u1, u2, u7, u4, u1, u10, u23, u1, u1, u1, u1, u1, u1, u1, u1},
           {u2, u1, u2, u7, u4, u1, u10, u23}} do
    {cpu_start, cpu_kind, cpu_addr, cpu_endp, cpu_data1, cpu_len, cpu_split} = cpu
    {iso_req, iso_addr, iso_endp, iso_len, iso_split} = iso
    {bulk_req, bulk_addr, bulk_endp} = bulk
    {x_busy, x_done, x_rx_we} = x

    idle = owner == @none and x_busy == 0
    go_iso = idle and iso_req == 1
    go_cpu = idle and iso_req == 0 and cpu_pend == 1
    go_bulk = idle and iso_req == 0 and cpu_pend == 0 and cpu_start == 0 and bulk_req == 1

    # to the engine: iso OUT from its own buffer, the CPU's latched command, or bulk IN
    {x_start, x_kind, x_addr, x_endp, x_data1, x_len, x_split} =
      cond do
        go_iso -> {1, 1, iso_addr, iso_endp, 0, iso_len, iso_split}
        go_cpu -> {1, k, a, e, d1, n, sp}
        go_bulk -> {1, 2, bulk_addr, bulk_endp, 0, 0, 0}
        true -> {0, 2, bulk_addr, bulk_endp, 0, 0, 0}
      end

    is_iso = if owner == @iso, do: 1, else: 0
    is_cpu = if owner == @cpu, do: 1, else: 0
    is_bulk = if owner == @bulk, do: 1, else: 0

    out =
      {x_start, x_kind, x_addr, x_endp, x_data1, x_len, x_split,
       if(go_bulk, do: 1, else: 0), if(go_iso, do: 1, else: 0),
       x_done &&& is_iso, is_iso, x_done &&& is_cpu, x_done &&& is_bulk, x_rx_we &&& is_cpu, x_rx_we &&& is_bulk}

    next =
      if rst == 1 do
        {@none, 0, k, a, e, d1, n, sp}
      else
        {pend1, k1, a1, e1, d11, n1, sp1} =
          if cpu_start == 1,
            do: {1, cpu_kind, cpu_addr, cpu_endp, cpu_data1, cpu_len, cpu_split},
            else: {cpu_pend, k, a, e, d1, n, sp}

        {owner2, pend2} =
          cond do
            go_iso -> {@iso, pend1}
            go_cpu -> {@cpu, 0}
            go_bulk -> {@bulk, pend1}
            true -> {owner, pend1}
          end

        {if(x_done == 1, do: @none, else: owner2), pend2, k1, a1, e1, d11, n1, sp1}
      end

    {out, next}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires ----

  definstance xact_arb, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    # (the isochronous OUT port, the FM radio's USB speaker, is not used)
    {reset(:ulpi),
     {input(:cpu_start, clock: :ulpi), input(:cpu_kind, clock: :ulpi), input(:cpu_addr, clock: :ulpi),
      input(:cpu_endp, clock: :ulpi), input(:cpu_data1, clock: :ulpi), input(:cpu_len, clock: :ulpi),
      input(:cpu_split, clock: :ulpi)},
     {0, 0, 0, 0, 0} :: {u1, u7, u4, u10, u23},
     {input(:bulk_req, clock: :ulpi), input(:bulk_addr, clock: :ulpi), input(:bulk_endp, clock: :ulpi)},
     {input(:x_busy, clock: :ulpi), input(:x_done, clock: :ulpi), input(:x_rx_we, clock: :ulpi)}}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0, 0, 0, 0, 0}, &arb/2, output: :comb, reset: false)
    |> output([:xa_start, :xa_kind, :xa_addr, :xa_endp, :xa_data1, :xa_len, :xa_split, :bulk_go, :iso_go,
               :iso_done, :x_from_iso, :cpu_done, :bulk_done, :cpu_rx_we, :bulk_rx_we])
  end
end
