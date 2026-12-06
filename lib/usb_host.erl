%% The USB host for device drivers written in Elixir or Erlang (docs/driver-guide.md): each call goes to the
%% driver's process, EHLS.USBHost.Driver (lib/usb_host_driver.ex), started at the first one, over the package
%% EHLS.USBHost (use EHLS, blocks: [EHLS.USBHost]).
-module(usb_host).
-export([bus_reset/0, phy_reset/0, enumerate/0, ctrl_in/3, ctrl_out/3,
         bulk_in_start/3, bulk_in_stop/0, bulk_in_stats/0, debug/0]).

-define(DRIVER, 'Elixir.EHLS.USBHost.Driver').

%% VBUS on, wait for a device, reset the bus with the high-speed handshake, start the SOFs.
-spec bus_reset() -> ok | {error, integer()}.
bus_reset() -> ?DRIVER:call(bus_reset).

%% A reset pulse to the PHY (it sometimes does not answer after power-up); then bus_reset/0.
-spec phy_reset() -> ok.
phy_reset() -> ?DRIVER:call(phy_reset).

%% Descriptors, address, configuration, directly or behind a USB 2.0 hub. Addr: the
%% high-speed device's address; DeviceDescriptor: its 18 bytes. Step: the step that failed.
-spec enumerate() -> {ok, Addr :: 1..127, DeviceDescriptor :: binary()} | {error, Step :: integer()}.
enumerate() -> ?DRIVER:call(enumerate).

%% A control transfer from the device on endpoint 0: Setup is the 8-byte SETUP packet, Len
%% the bytes asked for (at most 256); Data what came (NAKs and errors are retried).
-spec ctrl_in(Addr :: 0..127, Setup :: <<_:64>>, Len :: 0..256) ->
    {ok, Data :: binary()} | {error, {Err :: integer(), Stage :: integer(), Pid :: integer()}}.
ctrl_in(Addr, Setup, Len) -> ?DRIVER:call({ctrl_in, Addr, Setup, Len}).

%% A control transfer to the device on endpoint 0 (Data at most 256 bytes).
-spec ctrl_out(Addr :: 0..127, Setup :: <<_:64>>, Data :: binary()) ->
    ok | {error, {Err :: integer(), Stage :: integer(), Pid :: integer()}}.
ctrl_out(Addr, Setup, Data) -> ?DRIVER:call({ctrl_out, Addr, Setup, Data}).

%% The bulk IN engine on: a continuous bulk IN from Endpoint of Addr into the pipeline's
%% usb_bulk_in(); Data1First: the data toggle the device starts with.
-spec bulk_in_start(Addr :: 1..127, Endpoint :: 1..15, Data1First :: boolean()) -> ok.
bulk_in_start(Addr, Endpoint, Data1First) -> ?DRIVER:call({bulk_in_start, Addr, Endpoint, Data1First}).

-spec bulk_in_stop() -> ok.
bulk_in_stop() -> ?DRIVER:call(bulk_in_stop).

%% Rolling counters of the bulk IN engine (below 2^27; Errors: errs[15:0]).
-spec bulk_in_stats() -> {Packets :: integer(), Naks :: integer(), Errors :: integer()}.
bulk_in_stats() -> ?DRIVER:call(bulk_in_stats).

%% The host's state for diagnosing a stopped stream: the ULPI link levels, sof_stat,
%% xfer_stat >> 5, the PHY's registers 0x04 | 0x07 << 8 | 0x0A << 16 (0xFF each when a read
%% fails), the last RX CMD.
-spec debug() -> {integer(), integer(), integer(), integer(), integer()}.
debug() -> ?DRIVER:call(debug).
