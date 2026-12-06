defmodule EHLS.USBHost do
  @moduledoc """
  USB 2.0 high-speed host for elixir-hls / atomvm-tang25k-hls (`EHLS.Blocks`), on a USB3300 ULPI PHY, written in
  elixir-hls: the package's circuits on its pads. Each block's module (lib/, beside this one) places its own step on the
  package's wires on the ULPI clock; `EHLS.USBHost.Control` has the CPU's registers and the crossings between the
  clocks. The domain :ulpi is reset by the CPU's ctrl (the PHY's reset) and the SoC's reset, released on the ULPI
  clock (the PHY stops that clock while it is in reset).

      use EHLS, blocks: [EHLS.USBHost]                           # USB3300 on J4 / J5
      use EHLS, blocks: [{EHLS.USBHost, pins: [stp: "j4:0"]}]   # other pins than the defaults

    * `usb_bulk_in()`: source, the payload of a continuous bulk IN, one byte per word (a device driver, e.g.
      atomvm-tang25k-rtlsdr, sets up the device and starts the engine). The engine waits while the pipeline is
      full, and drops nothing; while it is stopped the bytes are dropped.

  The host is there whenever the package is used (the CPU's transfers alone, without a pipeline, too). The C side is
  src/usb/ (ULPI registers, bus reset and the HS handshake, transactions, enumeration, hubs), on the registers
  `usbh_*` (the names and layouts of the C's `CSR_USBH_*`) and the packet buffers in the window `usbh_mem` (TX at 0,
  RX at 0x800).

  Supported for now: what atomvm-fm-radio needs. In a pipeline only bulk IN (no blocks for bulk OUT, interrupt or
  isochronous transfers); from the CPU, control transfers and single transactions.
  """
  @behaviour EHLS.Blocks

  # signal -> LiteX connector pins (Dock: J4 / J5; the timing-critical ones in one bank, CLK = C11 GCLKT_13)
  @pins %{
    # J4-5 C11
    clk: "j4:3",
    # DATA0..3 = J5-9, 10, 11, 12 (E11 E10 A11 A10); DATA4..7 = J4-6, 8, 10, 12 (C10 B10 D10 G10)
    data: ~w(j5:1 j5:5 j5:0 j5:4 j4:7 j4:6 j4:5 j4:4),
    # J4-7 B11
    dir: "j4:2",
    # J4-9 D11
    nxt: "j4:1",
    # J4-11 G11
    stp: "j4:0",
    # J5-5 L5 (the module pulls it down: it may be left unconnected)
    rst: "j5:3"
  }

  # USB3300 DS Table 6.2 + 0.5 ns skew allowance (ns): the PHY's clock-to-out 2..5, its setup 5, hold 0
  @inputs [clock: :ulpi_clk, min: 1.5, max: 5.5]
  @outputs [clock: :ulpi_clk, setup: 5.5, hold: 0.5]

  # the wires between the circuits (the blocks, EHLS.USBHost.Control), all on the ULPI clock
  @wires %{
    # the link: a register access, the packet to send, what it receives
    reg_req: 1, reg_we: 1, reg_addr: 6, reg_wdata: 8, reg_done: 1, reg_rdata: 8,
    # the CPU's commands: the answers on the ULPI clock, and the last of each kept in :sys (the ack)
    reg_answer_u: 25, reg_acked: 24, xfer_answer_u: 41, xfer_acked: 40,
    # the bus reset's PHY register writes, before the CPU's
    seq_req: 1, seq_addr: 6, seq_wdata: 8, seq_done: 1,
    # the bus reset's answer on the ULPI clock and the last one kept in :sys (the ack)
    reset_answer_u: 17, reset_acked: 16,
    tx_valid: 1, tx_data: 8, tx_last: 1, tx_ack: 1, tx_done: 1, tx_abort: 1,
    rxcmd: 8, rx_active: 1, rx_valid: 1, rx_data: 8, rx_end: 1, rx_err: 1, link_dbg_u: 16,
    # the transmit sources (chirp, SOF, transactions) and the mux's answers, a bit each
    c_valid: 1, c_data: 8, c_last: 1, f_valid: 1, f_data: 8, f_last: 1, x_valid: 1, x_data: 8, x_last: 1,
    s_ack: 3, s_done: 3, s_abort: 3,
    # the chirp
    chirp_arm: 1, chirp_min_pairs: 3, chirp_seg_len: 16,
    chirp_fires: 8, chirp_k_seen: 1, chirp_aborted: 1, chirp_busy: 1,
    # the SOF generator
    sof_en: 1, frame_load: 1, frame_init: 11,
    sof_frame_u: 11, sof_uframe: 3, sof_pulse: 1, uf_timer: 16, sof_sent: 16, sof_missed: 16,
    # the CPU's transaction, the arbiter, the engine
    cpu_start: 1, cpu_kind: 2, cpu_addr: 7, cpu_endp: 4, cpu_data1: 1, cpu_len: 10, cpu_split: 23, cpu_off: 9,
    xa_start: 1, xa_kind: 2, xa_addr: 7, xa_endp: 4, xa_data1: 1, xa_len: 10, xa_split: 23,
    bulk_go: 1, iso_go: 1, iso_done: 1, x_from_iso: 1, cpu_done: 1, bulk_done: 1, cpu_rx_we: 1, bulk_rx_we: 1,
    x_busy: 1, x_rx_we: 1, rx_waddr: 9, rx_wbyte: 8, x_done: 1, x_pid: 8, x_rx_len: 10, x_flags: 6, x_count: 16,
    buf_tx_raddr: 9, buf_tx_rbyte: 8,
    # the bulk IN engine
    bulk_en: 1, bulk_init_toggle: 1, bulk_addr: 7, bulk_endp: 4, bulk_nak_gap: 16,
    bulk_req: 1, m_valid: 1, m_data: 8, bulk_pkts_u: 32, bulk_naks_u: 32, bulk_errs_u: 16, bulk_dups_u: 16,
    bulk_toggle: 1
  }

  @impl true
  def soc, do: :litex

  @impl true
  def gateware, do: "usbh"

  @impl true
  def blocks, do: %{usb_bulk_in: {:source, 0}}

  @impl true
  def types, do: %{usb_bulk_in: {nil, :u8}}

  @impl true
  def peripherals, do: []

  @impl true
  def circuits,
    do: [EHLS.USBHost.ULPILink, EHLS.USBHost.TxMux, EHLS.USBHost.HSChirp, EHLS.USBHost.SOF, EHLS.USBHost.XactArb,
         EHLS.USBHost.Xact, EHLS.USBHost.BulkIn, EHLS.USBHost.Bufs, EHLS.USBHost.Control]

  @impl true
  def endpoints(options) do
    pins = pins(options)

    %{
      # the pads
      ulpi_clk: {:clock, pins.clk, 16.667},
      dir: {:pins, :in, pins.dir, timing: @inputs},
      nxt: {:pins, :in, pins.nxt, timing: @inputs},
      data: {:bus, pins.data, enable: :data_oe, timing: @inputs ++ Keyword.take(@outputs, [:setup, :hold])},
      stp: {:pins, :out, pins.stp, timing: @outputs},
      rst: {:pins, :out, pins.rst},
      # the registers (the C's CSR_USBH_*)
      ctrl: {:register, :w, 1},
      reg_cmd: {:register, :w, 32, written: :reg_go},
      reg_stat: {:register, :r, 32},
      ulpi_freq_value: {:register, :r, 32},
      chirp_ctrl: {:register, :w, 32},
      chirp_stat: {:register, :r, 32},
      reset_cmd: {:register, :w, 32, written: :reset_go},
      reset_stat: {:register, :r, 32},
      sof_ctrl: {:register, :w, 1, written: :sof_ctrl_go},
      sof_frame: {:register, :w, 11, written: :sof_go},
      sof_stat: {:register, :r, 32},
      xfer_cmd: {:register, :w, 32, written: :xfer_go},
      xfer_stat: {:register, :r, 32},
      xfer_split: {:register, :w, 23},
      # where the transaction's OUT data starts in tx_buf and its IN data goes in rx_buf (bytes, modulo 512)
      xfer_off: {:register, :w, 9},
      bulk_ctrl: {:register, :w, 32},
      bulk_pkts: {:register, :r, 32},
      bulk_naks: {:register, :r, 32},
      bulk_err: {:register, :r, 32},
      link_dbg: {:register, :r, 16},
      # the packet buffers, the window usbh_mem
      tx_buf: {:memory, :w, :u8, 512},
      rx_buf: {:memory, :r, :u8, 512, at: 0x800},
      # the bulk IN payload, taken as the pipeline can
      usb_bulk_in: {:source, :u8, buffer: 1024, ready: :iq_ready}
    }
    |> Map.merge(Map.new(@wires, fn {name, width} -> {name, {:wire, width}} end))
  end

  # the pins: the defaults with the application's (pins: [signal: pins])
  defp pins(options) do
    for {key, _} <- options, key != :pins,
        do: raise(ArgumentError, "EHLS.USBHost: unknown option #{inspect(key)} (pins)")

    Enum.reduce(options[:pins] || [], @pins, fn {signal, pins}, acc ->
      unless Map.has_key?(acc, signal),
        do: raise(ArgumentError, "EHLS.USBHost: unknown pin #{inspect(signal)} (#{Enum.map_join(Map.keys(@pins), ", ", &inspect/1)})")

      Map.put(acc, signal, if(signal == :data and is_binary(pins), do: String.split(pins), else: pins))
    end)
  end
end
