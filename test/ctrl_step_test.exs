defmodule CtrlStepTest do
  # EHLS.USBHost.Ctrl.ctrl_step against a device model, the cases a control transfer
  # meets on the bus (NAKs, errors, STALL, NYET and PING, splits behind a hub)
  use ExUnit.Case, async: true

  @ok 0
  @eio 1
  @eagain 2
  @epipe 3
  @eproto 4

  @ack 0xD2
  @stall 0x1E

  @desc for(i <- 0..17, into: <<>>, do: <<0x10 + i>>)
  # GET_DESCRIPTOR (device), wLength
  defp get_desc(len), do: <<0x80, 6, 0, 1, 0, 0, len::little-16>>
  # SET_ADDRESS 5
  @set_address <<0x00, 5, 5, 0, 0, 0, 0, 0>>
  # a vendor OUT with data, wLength
  defp vendor_out(len), do: <<0x40, 0x10, 0, 0, 0, 0, len::little-16>>

  defp route(mps0 \\ 64, hub \\ 0, port \\ 0, ls \\ 0), do: {mps0, hub, port, ls}

  defp ctrl_in(dev_opts, len, route \\ route()) do
    CtrlRunner.run(USBDeviceModel.new(dev_opts), :in, 0, get_desc(len), len, route)
  end

  test "an IN transfer in one packet: SETUP, DATA1, the status (an OUT ZLP DATA1)" do
    r = ctrl_in([desc: @desc], 18)
    assert {r.status, r.count, r.data} == {@ok, 18, @desc}
    assert Enum.map(r.xacts, &elem(&1, 0)) == [0, 2, 1]
    # SETUP from tx_buf at 0, 8 bytes; IN to rx_buf at 0; the status a ZLP DATA1
    assert [{0, 0, 0, 8, 0, 0}, {2, 0, 1, 0, 0, 0}, {1, 0, 1, 0, 0, 0}] == r.xacts
  end

  test "packets of mps0 gathered in rx_buf, the toggle alternating, a short packet ends it" do
    r = ctrl_in([desc: @desc, mps0: 8], 64, route(8))
    assert {r.status, r.count, r.data} == {@ok, 18, @desc}
    ins = for {2, _, d1, _, off, _} <- r.xacts, do: {d1, off}
    assert ins == [{1, 0}, {0, 8}, {1, 16}]
  end

  test "the data stage ends at wLength without a short packet" do
    r = ctrl_in([desc: @desc, mps0: 8], 16, route(8))
    assert {r.status, r.count} == {@ok, 16}
    assert binary_part(r.data, 0, 16) == binary_part(@desc, 0, 16)
  end

  test "NAKs are asked again and counted" do
    r = ctrl_in([desc: @desc, naks: 5], 18)
    assert {r.status, r.count, r.naks} == {@ok, 18, 5}
  end

  test "NAKs past 500 ms (4000 microframes): -EAGAIN in the data stage" do
    r = ctrl_in([desc: @desc, nak_forever: true], 18)
    assert {r.status, r.stage} == {@eagain, 2}
    assert r.naks > 4000 * 7
  end

  test "a repeated packet (our ACK lost) is taken once" do
    r = ctrl_in([desc: @desc, mps0: 8, lose_ack: [1]], 64, route(8))
    assert {r.status, r.count, r.data} == {@ok, 18, @desc}
    assert length(for({2, _, _, _, _, _} <- r.xacts, do: 1)) == 4
  end

  test "a packet repeated without end: 3 repeats in a row, then the whole transfer again, 3 tries, then -EIO (#14)" do
    r = ctrl_in([desc: @desc, mps0: 8, repeat_forever: true], 64, route(8))
    assert {r.status, r.stage} == {@eio, 2}
    # each try: the SETUP, the first IN taken, then 4 INs of the same packet (3 repeats asked again, the 4th fails)
    assert length(for({0, _, _, _, _, _} <- r.xacts, do: 1)) == 3
    assert length(for({2, _, _, _, _, _} <- r.xacts, do: 1)) == 3 * 5
  end

  test "errors are asked again, up to 3 in a row" do
    # the second and third transactions (the IN) time out twice, then it is answered
    r = ctrl_in([desc: @desc, errors: [1, 2]], 18)
    assert {r.status, r.count, r.errors} == {@ok, 18, 2}
  end

  test "4 errors in a row: the whole transfer again, 3 tries, then -EIO" do
    # every transaction times out
    r = ctrl_in([desc: @desc, errors: Enum.to_list(0..100)], 18)
    assert {r.status, r.stage, r.last_flags} == {@eio, 1, 1}
    # 3 tries of 4 SETUPs each
    assert length(r.xacts) == 12
  end

  test "an error in one try, then a good try" do
    # 4 errors on the first try's SETUP, the second try goes through
    r = ctrl_in([desc: @desc, errors: [0, 1, 2, 3]], 18)
    assert {r.status, r.count, r.errors} == {@ok, 18, 0}
  end

  test "a STALL in the data stage before any data: the transfer tried 3 times, then -EPIPE" do
    r = ctrl_in([desc: @desc, stall_in: 0], 18)
    assert {r.status, r.stage, r.last_pid} == {@epipe, 2, @stall}
    assert length(for({0, _, _, _, _, _} <- r.xacts, do: 1)) == 3
  end

  test "a STALL after full packets (no ZLP after a full last packet) ends the data stage" do
    desc = for i <- 0..63, into: <<>>, do: <<i>>
    r = ctrl_in([desc: desc, mps0: 64, stall_in: 1], 255)
    assert {r.status, r.count, r.data} == {@ok, 64, desc}
  end

  test "no data stage: SET_ADDRESS, the status an IN ZLP DATA1" do
    r = CtrlRunner.run(USBDeviceModel.new([]), :out, 0, @set_address, 0, route())
    assert {r.status, r.count} == {@ok, 0}
    assert Enum.map(r.xacts, &elem(&1, 0)) == [0, 2]
  end

  test "the status IN of an OUT with data: -EPROTO, not done (#14)" do
    r = CtrlRunner.run(USBDeviceModel.new(status_data: <<1, 2>>), :out, 0, @set_address, 0, route())
    assert {r.status, r.stage} == {@eproto, 3}
  end

  test "an OUT data stage in packets of mps0 from tx_buf after the SETUP, NYET followed by PINGs" do
    data = for i <- 0..19, into: <<>>, do: <<0xA0 + i>>
    dev = USBDeviceModel.new(mps0: 8, nyet_out: [1])
    r = CtrlRunner.run(dev, :out, 0, vendor_out(20), 20, route(8), data)
    assert {r.status, r.count} == {@ok, 20}
    assert r.dev.out == data
    outs = for {1, _, d1, len, off, _} <- r.xacts, len > 0, do: {d1, len, off}
    assert outs == [{1, 8, 8}, {0, 8, 16}, {1, 4, 24}]
    assert Enum.map(r.xacts, &elem(&1, 0)) == [0, 1, 1, 3, 1, 2]
  end

  test "behind a hub: start-split, complete-splits through NYETs, the hub's fields in each" do
    r = ctrl_in([desc: @desc, mps0: 8, hub: {3, 2}, nyets: 3], 64, route(8, 3, 2, 0))
    assert {r.status, r.count, r.data} == {@ok, 18, @desc}

    for {_, _, _, _, _, split} <- r.xacts do
      assert Bitwise.band(split, 1) == 1
    end
  end

  test "behind a hub: an ERR of the TT is a timeout, asked again" do
    r = ctrl_in([desc: @desc, hub: {3, 2}, tt_err: [1]], 18, route(64, 3, 2, 0))
    assert {r.status, r.count, r.errors} == {@ok, 18, 1}
  end

  test "behind a hub: a low-speed device sets S in the split" do
    r = ctrl_in([desc: @desc, mps0: 8, hub: {3, 2}], 18, route(8, 3, 2, 1))
    assert r.status == @ok

    for {_, _, _, _, _, split} <- r.xacts do
      assert Bitwise.band(Bitwise.bsr(split, 18), 1) == 1
    end
  end

  test "an answer of the SETUP other than ACK: -EPROTO, not tried again" do
    # (the model ACKs SETUP; a STALL to SETUP is not allowed by USB, checked as a protocol error via the step alone)
    idle = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}
    {{1, _, _}, s} = EHLS.USBHost.Ctrl.ctrl_step({{1, 1, 0, 18, 0, 0, 0}, route()}, idle)
    {{act, _, reply}, _} = EHLS.USBHost.Ctrl.ctrl_step({{2, 0, 0, 0, 0xC3, 0, 0}, route()}, s)
    assert act == 2
    assert elem(reply, 0) == 4
    _ = @ack
  end

  test "microframes as one event of n: the NAK limit counted by n, a NAK after 4000 of them ends the transfer" do
    alias EHLS.USBHost.Ctrl
    idle = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}
    r = route()
    # the request: SETUP out; its NAK: asked again
    {{1, {0, _, _, 8, _, _}, _}, st} = Ctrl.ctrl_step({{1, 1, 5, 18, 0, 0, 0}, r}, idle)
    {{1, {0, _, _, 8, _, _}, _}, st} = Ctrl.ctrl_step({{2, 0, 0, 0, 0x5A, 0, 0}, r}, st)
    # 3999 microframes in one event: no action, the next NAK asked again
    {{0, _, _}, st} = Ctrl.ctrl_step({{3, 0, 0, 3999, 0, 0, 0}, r}, st)
    {{1, _, _}, st} = Ctrl.ctrl_step({{2, 0, 0, 0, 0x5A, 0, 0}, r}, st)
    # one more: 500 ms; the next NAK ends it, -EAGAIN in the SETUP stage
    {{0, _, _}, st} = Ctrl.ctrl_step({{3, 0, 0, 1, 0, 0, 0}, r}, st)
    assert {{2, _, {2, 0, 1, 0x5A, _, _, _}}, _} = Ctrl.ctrl_step({{2, 0, 0, 0, 0x5A, 0, 0}, r}, st)
  end
end
