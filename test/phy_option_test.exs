defmodule EHLS.USBHost.PhyOptionTest do
  # the package's description (EHLS.Blocks.describe/2, what the build hands its backend) for each phy:; the
  # tests' build has no block options, so its circuits are the USB3300's
  use ExUnit.Case, async: true

  defp describe(options), do: EHLS.Blocks.describe(EHLS.USBHost, options)
  defp endpoint(d, name), do: Enum.find(d.endpoints, &(&1.name == name))

  test "phy: \"ulpi\" is the default: the USB3300's pads, its CLKOUT the clock, no Verilog module" do
    d = describe([])
    assert Map.delete(describe(phy: "ulpi"), :options) == Map.delete(d, :options)
    assert d.verilog == []
    assert %{kind: :clock, pins: ["j4:3"], period: 16.667} = endpoint(d, :ulpi_clk)
    assert %{kind: :pins, pins: ["j5:3"]} = endpoint(d, :rst)
    assert endpoint(d, :dx) == nil
  end

  test "phy: is a build option: a phy the circuits were not compiled for is refused" do
    error = assert_raise ArgumentError, fn -> describe(phy: "soft") end
    assert error.message =~ ~s(compiled for "ulpi")
    assert error.message =~ ~s(config :elixir_hls, block_options: [{EHLS.USBHost, phy: "soft"}])
  end

  test "phy: \"soft\": its pads on J4, the PHY's two related clocks, softphy_utmi beside the circuits" do
    e = EHLS.USBHost.endpoints([phy: "soft"], "soft")

    assert e.usbphy_pclk == {:clock, :module, 8.333}
    assert e.ulpi_clk == {:clock, :module, 16.667, related: :usbphy_pclk}
    assert e.usbphy_samples == {:wire, 16} and e.usbphy_ser_bits == {:wire, 4}
    for name <- [:dir, :nxt, :data, :stp, :rst], do: refute(Map.has_key?(e, name))
    assert {:pads, [p: "j4:0", n: "j4:4"], dx} = e.dx
    assert dx[:io_standard] == "LVCMOS33D" and dx[:drive] == 8 and dx[:diff_termination] == :off
    assert {:pads, [p: "j4:1", n: "j4:5"], cmpdp} = e.cmpdp
    assert cmpdp[:io_standard] == "LVDS25"
    assert {:pads, [p: "j4:3", n: "j4:7"], _} = e.cmpdm
    assert {:pads, [dp: "j4:2", dn: "j4:6"], term} = e.term
    assert term[:io_standard] == "LVCMOS33"
    assert e.utmi_data_out == {:wire, 8}

    %{softphy: m} = EHLS.USBHost.verilog(phy: "soft")
    assert m.module == "softphy_utmi"
    assert m.ports.clk60_o == {:out, :ulpi_clk}
    assert m.ports.pclk_o == {:out, :usbphy_pclk}
    assert m.ports.samples_o == {:out, :usbphy_samples, clock: :usbphy_pclk}
    assert m.ports.rst_o == {:out, :usbphy_rst, clock: :ulpi_clk}
    refute Map.has_key?(m.ports, :utmi_data_out)
    assert m.ports.usb_term_dn == {:inout, {:pads, :term, :dn}}
    assert Enum.map(m.sources, &Path.basename/1) |> List.last() == "softphy_utmi.v"
    assert Enum.all?(m.sources, &File.exists?/1)
    assert Enum.any?(m.sdc, &(&1 =~ "{instance}/u_io/u_clkdiv_60/CLKOUT"))
    assert Enum.any?(m.sdc, &(&1 =~ "{instance}/u_io/u_clkdiv_p/CLKOUT"))
    assert EHLS.USBHost.verilog([]) == %{}
  end

  test "pins: names the chosen PHY's signals" do
    e = EHLS.USBHost.endpoints([phy: "soft", pins: [dx_p: "j5:0", dx_n: "j5:4"]], "soft")
    assert {:pads, [p: "j5:0", n: "j5:4"], _} = e.dx

    error = assert_raise ArgumentError, fn -> EHLS.USBHost.endpoints([phy: "soft", pins: [stp: "j4:0"]], "soft") end
    assert error.message =~ ~s(unknown pin :stp for phy: "soft")

    error = assert_raise ArgumentError, fn -> describe(pins: [dx_p: "j4:0"]) end
    assert error.message =~ ~s(unknown pin :dx_p for phy: "ulpi")
  end

  test "an unknown phy or option" do
    error = assert_raise ArgumentError, fn -> describe(phy: "utmi") end
    assert error.message =~ ~s(phy: is "ulpi")

    error = assert_raise ArgumentError, fn -> describe(clock: 60) end
    assert error.message =~ "unknown option :clock"
  end
end
