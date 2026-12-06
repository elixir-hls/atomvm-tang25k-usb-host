defmodule DriverRandomTest do
  # EHLS.USBHost.Driver on FakeUSB with random answers (NAKs, errors, NYETs, the CPU's time between transactions),
  # checked against what must hold whatever the answers:
  #   * the transfer ends (a GenServer call within its time-out);
  #   * a run of NAKs on one packet lasts at most 500 ms (4000 microframes) and one jump;
  #   * -EAGAIN only after nearly 4000 microframes without the packet taken;
  #   * success when nothing in the script should fail it (errors at most 2 in a row, NAK runs well under 500 ms).
  use ExUnit.Case, async: false
  alias EHLS.USBHost.Driver

  @desc <<18, 1, 0, 2, 0, 0, 0, 64, 0xDA, 0x0B, 0x38, 0x28, 0, 1, 1, 2, 3, 1>>
  @cfg <<9, 2, 34, 0, 2, 1, 4, 0x80, 250>> <> :binary.copy(<<0xAB>>, 25)
  @fs_desc <<18, 1, 0, 2, 0, 0, 0, 8, 0x8C, 0x0D, 0x14, 0x00, 0, 1, 1, 2, 0, 1>>
  @fs_cfg <<9, 2, 100, 0, 3, 1, 0, 0x80, 50>> <> :binary.copy(<<0xCD>>, 91)
  # the largest jump before an answer (a NYET's, while the CPU waits, up to 4500)
  @max_jump 300
  @nak 0x5A
  @ack 0xD2

  # mild: no long NAK runs or late looks
  defp script(mild) do
    for _ <- 1..Enum.random(20..60), reduce: [] do
      acc ->
        case if(mild, do: 14 + :rand.uniform(86), else: :rand.uniform(100)) do
          n when n <= 8 ->
            # a long run of NAKs, often past 500 ms
            acc ++ for(_ <- 1..Enum.random(20..60), do: {:nak, Enum.random(50..@max_jump)})

          n when n <= 14 ->
            # a NYET, the CPU looking late (up to 500 ms), then NAKs
            acc ++ [{:nyet, Enum.random(0..4500)}] ++ for(_ <- 1..Enum.random(5..30), do: {:nak, Enum.random(0..200)})

          n when n <= 50 -> acc ++ [{:ok, Enum.random(0..20)}]
          n when n <= 75 -> acc ++ [{:nak, Enum.random(0..40)}]
          n when n <= 85 -> acc ++ [{:err, Enum.random(0..20)}]
          _ -> acc ++ [{:nyet, Enum.random(0..20)}]
        end
    end
  end

  # the answers of the call (not the start-splits'), oldest first
  defp answers(fake, before), do: fake |> Agent.get(& &1.answers) |> Enum.take(length(Agent.get(fake, & &1.answers)) - before) |> Enum.reverse() |> Enum.reject(&elem(&1, 3))

  # runs of NAKs in a row: their spans in microframes
  defp nak_spans(answers) do
    answers
    |> Enum.chunk_by(&(elem(&1, 0) == @nak))
    |> Enum.filter(&(elem(hd(&1), 0) == @nak))
    |> Enum.map(&(elem(List.last(&1), 2) - elem(hd(&1), 2)))
  end

  # the answers since the last one that took a packet (ACK or data), oldest first
  defp tail_untaken(answers) do
    answers |> Enum.reverse() |> Enum.take_while(&(elem(&1, 0) in [@nak, 0x96, 0] or elem(&1, 1) != 0)) |> Enum.reverse()
  end

  # runs of answers that took no packet (NAK, NYET, errors), oldest first
  defp untaken_runs(answers) do
    answers
    |> Enum.chunk_by(&untaken?/1)
    |> Enum.filter(&untaken?(hd(&1)))
  end

  defp untaken?({pid, flags, _, _}), do: pid in [@nak, 0x96, 0] or flags != 0

  defp benign?(script) do
    errs_ok = script |> Enum.chunk_by(&(elem(&1, 0) == :err)) |> Enum.all?(&(elem(hd(&1), 0) != :err or length(&1) <= 2))

    naks_ok =
      script |> Enum.chunk_by(&(elem(&1, 0) == :nak))
      |> Enum.all?(&(elem(hd(&1), 0) != :nak or Enum.sum(Enum.map(&1, fn {_, j} -> j + 10 end)) < 3000))

    errs_ok and naks_ok
  end

  for seed <- 1..40 do
    test "random answers, seed #{seed}" do
      :rand.seed(:exsss, {unquote(seed), 7, 11})
      fake = FakeUSB.start({:hub, %{1 => %{speed: :high, desc: @desc, cfg: @cfg}, 2 => %{speed: :full, desc: @fs_desc, cfg: @fs_cfg}}})
      :persistent_term.put(FakeHW, fake)
      {:ok, drv} = GenServer.start_link(Driver, hw: FakeHW)
      :ok = GenServer.call(drv, :bus_reset)
      {:ok, 2, _} = GenServer.call(drv, :enumerate)

      {addr, desc} = if :rand.uniform(2) == 1, do: {2, @desc}, else: {3, @fs_desc}
      script = script(rem(unquote(seed), 3) == 0)
      before = length(Agent.get(fake, & &1.answers))
      Agent.update(fake, &%{&1 | script: script})

      # it ends
      r = GenServer.call(drv, {:ctrl_in, addr, <<0x80, 6, 0, 1, 0, 0, 18, 0>>, 18}, 30_000)
      ans = answers(fake, before)

      # the NAK limit: no run of NAKs past 500 ms and one jump (and the reads in between)
      for span <- nak_spans(ans), do: assert(span <= 4000 + @max_jump + 50, "a NAK run of #{span} microframes")

      # the limit is checked at each NAK: in a run without the packet taken (and no errors, which may start the
      # transfer again), every NAK but the last within 500 ms of the run's start, however late the CPU looked
      for run <- untaken_runs(ans), Enum.all?(run, &(elem(&1, 1) == 0)) do
        t0 = elem(hd(run), 2)

        for {@nak, _, t, _} <- Enum.drop(run, -1),
            do: assert(t - t0 < 4000 + 20, "a NAK #{t - t0} microframes into a run, not the last")
      end

      case r do
        {:ok, got} ->
          assert got == desc

        {:error, {-11, _, _}} ->
          # -EAGAIN: nearly 500 ms since the packet was last taken
          t = tail_untaken(ans)
          span = elem(List.last(t), 2) - elem(hd(t), 2)
          assert span >= 4000 - @max_jump - 50, "-EAGAIN after #{span} microframes"

        {:error, {e, _, _}} ->
          assert e in [-5, -32, -71], "unexpected #{inspect(r)}"
      end

      if benign?(script), do: assert({:ok, desc} == r, "a benign script failed: #{inspect(r)}")
      _ = @ack
    end
  end
end
