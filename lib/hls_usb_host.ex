defmodule EHLS.USBHost do
  @moduledoc """
  USB 2.0 high-speed host for elixir-hls / atomvm-tang25k-hls (`EHLS.Blocks`), on a USB3300 ULPI PHY or the soft PHY,
  written in elixir-hls: the package's circuits on its pads. Each block's module (lib/, beside this one) places its own step on the
  package's wires on the ULPI clock; `EHLS.USBHost.Control` has the CPU's registers and the crossings between the
  clocks. The domain :ulpi is reset by the CPU's ctrl (the PHY's reset) and the SoC's reset, released on the ULPI
  clock (the PHY stops that clock while it is in reset).

      use EHLS, blocks: [EHLS.USBHost]                           # USB3300 on J4 / J5
      use EHLS, blocks: [{EHLS.USBHost, pins: [stp: "j4:0"]}]   # other pins than the defaults

      config :elixir_hls, block_options: [{EHLS.USBHost, phy: "soft"}]   # the soft PHY on J4 (config/config.exs)

  `phy:` is `"ulpi"` (the default, a USB3300) or `"soft"`: a USB 2.0 HS PHY in the FPGA (no PHY chip; the pins, a
  few resistors and two LVDS comparators), its Gowin primitives in Verilog (gateware/rtl/softphy/, the package's
  `verilog/1`), its link `EHLS.USBHost.UTMILink`, its clock (`ulpi_clk`) the PHY's clk60. The PHY chooses the
  circuits, so `phy:` is an option of the build (`config :elixir_hls, block_options:`, which the circuits are compiled
  with), not of `use EHLS`. `pins:` names the chosen PHY's signals: for `"ulpi"` clk, data, dir, nxt, stp, rst; for `"soft"` dx_p / dx_n (D+ / D- through 100R, an LVCMOS33D pair), cmpdp_p / cmpdp_n (the D+
  comparator: D+ / VREF, LVDS25), cmpdm_p / cmpdm_n (the D- comparator: VREF / D-), term_dp / term_dn (the 36R
  terminations). Each pair must be a differential pair of the FPGA (P / N) in a 3.3 V bank. The driver is the same
  for both.

    * `usb_bulk_in()`: source, the payload of a continuous bulk IN, one byte per word (a device driver, e.g.
      atomvm-tang25k-rtlsdr, sets up the device and starts the engine). The engine waits while the pipeline is
      full, and drops nothing; while it is stopped the bytes are dropped.

  The host is there whenever the package is used (the CPU's transfers alone, without a pipeline, too). The C side is
  EHLS.USBHost.Driver (ULPI registers, bus reset and the HS handshake, transactions, enumeration, hubs), on the registers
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

  # the soft PHY on Dock J4: j4:0..7 = G11 D11 B11 C11 G10 D10 B10 C10, its pairs at the same PMOD positions
  @soft_pins %{
    # PMOD 1 / 7: through 100R to D+ / D-
    dx_p: "j4:0", dx_n: "j4:4",
    # PMOD 2 / 8: D+ / VREF
    cmpdp_p: "j4:1", cmpdp_n: "j4:5",
    # PMOD 4 / 10: VREF / D-
    cmpdm_p: "j4:3", cmpdm_n: "j4:7",
    # PMOD 3 / 9: the 36R terminations
    term_dp: "j4:2", term_dn: "j4:6"
  }

  # the soft PHY's Verilog (gateware/rtl/softphy/), the package first
  @softphy Enum.map(~w(softphy_io.v pll_usb60.v pll_hs960.v softphy_utmi.v),
                    &Path.expand("../gateware/rtl/softphy/#{&1}", __DIR__))
  for path <- @softphy, do: @external_resource path

  # its clocks (the PLL's 960 / 480 MHz, the two CLKDIVs: pclk 120 MHz, clk60 60 MHz) as one asynchronous group; the
  # CLKDIVs leave reset up to one 480 MHz period apart: 2.1 ns setup uncertainty between them (the author's
  # timing_sl.sdc)
  @softphy_sdc [
    "create_clock -name usbphy_f960 -period 1.0417 -waveform {0 0.5208} [get_pins {{instance}/u_pll_os/PLLA_inst/CLKOUT0}]",
    "create_clock -name usbphy_f480 -period 2.0833 -waveform {0 1.0417} [get_pins {{instance}/u_pll_os/PLLA_inst/CLKOUT1}]",
    "create_clock -name usbphy_pclk -period 8.3333 -waveform {0 4.1667} [get_pins {{instance}/u_io/u_clkdiv_p/CLKOUT}]",
    "create_clock -name usbphy_clk60 -period 16.6667 -waveform {0 8.3333} [get_pins {{instance}/u_io/u_clkdiv_60/CLKOUT}]",
    "set_clock_groups -asynchronous -group [get_clocks {usbphy_f960 usbphy_f480 usbphy_pclk usbphy_clk60}]",
    "set_false_path -from [get_clocks {usbphy_pclk}] -to [get_clocks {usbphy_f960 usbphy_f480}]",
    "set_clock_uncertainty -setup -from [get_clocks {usbphy_clk60}] -to [get_clocks {usbphy_pclk}] 2.1",
    "set_clock_uncertainty -setup -from [get_clocks {usbphy_pclk}] -to [get_clocks {usbphy_clk60}] 2.1"
  ]

  # the soft PHY's wires: the UTMI between its line coding (EHLS.USBHost.SoftLine) and the link, on clk60; between
  # softphy_utmi (the primitives), the front end (EHLS.USBHost.SoftFront, pclk) and the line coding
  @utmi %{utmi_data_out: 8, utmi_txvalid: 1, utmi_txready: 1, utmi_data_in: 8, utmi_rxactive: 1, utmi_rxvalid: 1,
          utmi_rxerror: 1, utmi_linestate: 2, utmi_opmode: 2, utmi_xcvrselect: 2, utmi_termselect: 1,
          utmi_phy_reset: 1,
          # pclk: the deserialisers, the serialiser, resets, ph
          usbphy_prst: 1, usbphy_ph: 1, usbphy_samples: 16, usbphy_cdp: 16, usbphy_cdn: 16, usbphy_ser_bits: 4,
          usbphy_dx_oen: 1, usbphy_se0_drv: 1,
          # pclk: inside the front end
          usbphy_samples_m: 16, usbphy_sq: 1, usbphy_reacq: 1, usbphy_sq_long: 1, usbphy_bits: 5, usbphy_nbits: 4,
          usbphy_act: 1, usbphy_gb_valid: 1, usbphy_gb_word: 8, usbphy_se0: 1, usbphy_dd: 1, usbphy_w_oe: 1,
          # pclk -> clk60: the receive view
          usbphy_m_dd: 8, usbphy_m_dd_valid: 1, usbphy_m_dp: 8, usbphy_m_dn: 8,
          # clk60: the line coding's reset, its line levels and the HS termination
          usbphy_rst: 1, usbphy_tx_dp: 8, usbphy_tx_dn: 8, usbphy_tx_oe: 1, usbphy_term_en: 1}

  # USB3300 DS Table 6.2 + 0.5 ns skew allowance (ns): the PHY's clock-to-out 2..5, its setup 5, hold 0
  @inputs [clock: :ulpi_clk, min: 1.5, max: 5.5]
  @outputs [clock: :ulpi_clk, setup: 5.5, hold: 0.5]

  # the wires between the circuits (the blocks, EHLS.USBHost.Control), all on the ULPI clock
  @wires %{
    # the link: a register access, the packet to send, what it receives
    reg_req: 1, reg_we: 1, reg_addr: 6, reg_wdata: 8, reg_done: 1, reg_rdata: 8,
    # the bus reset's PHY register writes, before the CPU's
    seq_req: 1, seq_addr: 6, seq_wdata: 8, seq_done: 1, resetting: 1,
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

  # The PHY's circuits (its link) are chosen as the circuit modules are compiled: by the build's block options
  # (config :elixir_hls, block_options), as this module is compiled too. The options of `use EHLS` reach the
  # package's endpoints and Verilog, not those compiles: endpoints/1 refuses a phy: the circuits were not built for.
  [{_, build_options}] = EHLS.Blocks.configured([{__MODULE__, []}], __ENV__)
  @circuit_phy Keyword.get(build_options, :phy, "ulpi")

  @doc false
  # a circuit module's definstances for one PHY only (the options of the build, as the module is compiled)
  defmacro on_phy(phy, do: block) do
    if circuit_phy(__CALLER__) == phy, do: block
  end

  @doc false
  def circuit_phy(caller) do
    [{__MODULE__, options}] = EHLS.Blocks.configured([{__MODULE__, []}], caller)
    phy(options)
  end

  @impl true
  def circuits,
    do: [EHLS.USBHost.ULPILink, EHLS.USBHost.UTMILink, EHLS.USBHost.TxMux, EHLS.USBHost.HSChirp, EHLS.USBHost.SOF, EHLS.USBHost.XactArb,
         EHLS.USBHost.Xact, EHLS.USBHost.BulkIn, EHLS.USBHost.Bufs, EHLS.USBHost.Control,
         EHLS.USBHost.SoftFront, EHLS.USBHost.SoftLine]

  @impl true
  def endpoints(options), do: endpoints(options, @circuit_phy)

  @doc false
  # (circuit_phy: the PHY the package's circuits were compiled for)
  def endpoints(options, circuit_phy) do
    if phy(options) != circuit_phy do
      raise ArgumentError,
            "EHLS.USBHost: phy: #{inspect(phy(options))}, but the package's circuits were compiled for " <>
              "#{inspect(circuit_phy)}: the PHY is a build option, " <>
              "config :elixir_hls, block_options: [{EHLS.USBHost, phy: #{inspect(phy(options))}}]"
    end

    pads(phy(options), pins(options))
    |> Map.merge(%{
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
      # microframes (125 us) counted on the ULPI clock, SOF on or off: the driver's time for a transfer
      uframe: {:register, :r, 32},
      # the packet buffers, the window usbh_mem
      tx_buf: {:memory, :w, :u8, 512},
      rx_buf: {:memory, :r, :u8, 512, at: 0x800},
      # the bulk IN payload, taken as the pipeline can
      usb_bulk_in: {:source, :u8, buffer: 1024, ready: :iq_ready}
    })
    |> Map.merge(Map.new(@wires, fn {name, width} -> {name, {:wire, width}} end))
  end

  # the USB3300's pads, its clock the PHY's CLKOUT
  defp pads("ulpi", pins) do
    %{
      ulpi_clk: {:clock, pins.clk, 16.667},
      dir: {:pins, :in, pins.dir, timing: @inputs},
      nxt: {:pins, :in, pins.nxt, timing: @inputs},
      data: {:bus, pins.data, enable: :data_oe, timing: @inputs ++ Keyword.take(@outputs, [:setup, :hold])},
      stp: {:pins, :out, pins.stp, timing: @outputs},
      rst: {:pins, :out, pins.rst}
    }
  end

  # the soft PHY's pads (its Verilog's, as softphy.py had them), its wires, the clocks: its pclk and clk60, one VCO's
  # (every clk60 edge a pclk edge)
  defp pads("soft", pins) do
    pair = [pull: :none, vccio: "3.3", diff_termination: :off]

    %{
      usbphy_pclk: {:clock, :module, 8.333},
      ulpi_clk: {:clock, :module, 16.667, related: :usbphy_pclk},
      dx: {:pads, [p: pins.dx_p, n: pins.dx_n], [io_standard: "LVCMOS33D", drive: 8] ++ pair},
      cmpdp: {:pads, [p: pins.cmpdp_p, n: pins.cmpdp_n], [io_standard: "LVDS25"] ++ pair},
      cmpdm: {:pads, [p: pins.cmpdm_p, n: pins.cmpdm_n], [io_standard: "LVDS25"] ++ pair},
      term: {:pads, [dp: pins.term_dp, dn: pins.term_dn], io_standard: "LVCMOS33", pull: :none, drive: 8, vccio: "3.3"}
    }
    |> Map.merge(Map.new(@utmi, fn {name, width} -> {name, {:wire, width}} end))
  end

  @impl true
  def verilog(options) do
    case phy(options) do
      "ulpi" ->
        %{}

      "soft" ->
        p = fn wire -> {:out, wire, clock: :usbphy_pclk} end

        %{softphy: %{
            module: "softphy_utmi",
            sources: @softphy,
            ports: %{
              clk_ref: {:in, {:clock, :board, 50_000_000}},
              clk60_o: {:out, :ulpi_clk}, pclk_o: {:out, :usbphy_pclk},
              usb_dx_p: {:inout, {:pads, :dx, :p}}, usb_dx_n: {:inout, {:pads, :dx, :n}},
              usb_cmpdp_p: {:in, {:pads, :cmpdp, :p}}, usb_cmpdp_n: {:in, {:pads, :cmpdp, :n}},
              usb_cmpdm_p: {:in, {:pads, :cmpdm, :p}}, usb_cmpdm_n: {:in, {:pads, :cmpdm, :n}},
              usb_term_dp: {:inout, {:pads, :term, :dp}}, usb_term_dn: {:inout, {:pads, :term, :dn}},
              # the front end's (pclk)
              prst_o: p.(:usbphy_prst), ph_o: p.(:usbphy_ph), samples_o: p.(:usbphy_samples),
              cdp_o: p.(:usbphy_cdp), cdn_o: p.(:usbphy_cdn), ser_bits_i: {:in, :usbphy_ser_bits},
              dx_oen_i: {:in, :usbphy_dx_oen}, se0_drv_i: {:in, :usbphy_se0_drv},
              # the line coding's (clk60)
              term_en_i: {:in, :usbphy_term_en}, rst_o: {:out, :usbphy_rst, clock: :ulpi_clk},
              phy_reset: {:in, :utmi_phy_reset}
            },
            sdc: @softphy_sdc
          }}
    end
  end

  defp phy(options) do
    for {key, _} <- options, key not in [:pins, :phy],
        do: raise(ArgumentError, "EHLS.USBHost: unknown option #{inspect(key)} (phy, pins)")

    case Keyword.get(options, :phy, "ulpi") do
      phy when phy in ["ulpi", "soft"] -> phy
      other -> raise ArgumentError, "EHLS.USBHost: phy: is \"ulpi\" (a USB3300) or \"soft\" (the soft PHY), got #{inspect(other)}"
    end
  end

  # the pins: the chosen PHY's defaults with the application's (pins: [signal: pins])
  defp pins(options) do
    defaults = if phy(options) == "soft", do: @soft_pins, else: @pins

    Enum.reduce(options[:pins] || [], defaults, fn {signal, pins}, acc ->
      unless Map.has_key?(acc, signal),
        do: raise(ArgumentError, "EHLS.USBHost: unknown pin #{inspect(signal)} for phy: #{inspect(phy(options))} " <>
                                 "(#{Enum.map_join(Enum.sort(Map.keys(defaults)), ", ", &inspect/1)})")

      Map.put(acc, signal, if(signal == :data and is_binary(pins), do: String.split(pins), else: pins))
    end)
  end
end
