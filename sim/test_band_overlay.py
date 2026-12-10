import cocotb
import os
import sys
import random
from pathlib import Path
from cocotb.triggers import Timer, FallingEdge
from cocotb_tools.runner import get_runner


test_file = os.path.basename(__file__).replace(".py", "")

IN_DELAY = 5
BASE_Y = 692
H_LATENCY = IN_DELAY
T_LATENCY = 0

BASS_RGB = (0xFF, 0x30, 0x30)
MID_RGB = (0x30, 0xE0, 0x30)
TREBLE_RGB = (0x30, 0x70, 0xFF)
PANEL_RGB = (0x18, 0x18, 0x18)
TICK_RGB = (0xFF, 0xFF, 0xFF)


class Model:
    def __init__(self):
        self.smooth = [0, 0, 0] # bass, mid, treble, latched on new_frame
        self.raw = [0, 0, 0]

    def new_frame(self, smooth, raw):
        self.smooth = list(smooth)
        self.raw = list(raw)

    def pixel(self, h, v, tunnel_rgb, tunnel_ad):
        if not tunnel_ad:
            return (0, 0, 0)
        in_panel = 16 <= h <= 135 and 424 <= v <= 703
        in_bass = 28 <= h <= 51
        in_mid = 64 <= h <= 87
        in_treble = 100 <= h <= 123
        if in_bass:
            col, color = 0, BASS_RGB
        elif in_mid:
            col, color = 1, MID_RGB
        else:
            col, color = 2, TREBLE_RGB
        in_column = in_bass or in_mid or in_treble
        s, r = self.smooth[col], self.raw[col]
        on_bar = in_column and v < BASE_Y and v >= BASE_Y - s
        on_tick = in_column and (v == BASE_Y - 1 - r or v == BASE_Y - r)
        if in_panel and on_tick:
            return TICK_RGB
        if in_panel and on_bar:
            return color
        if in_panel:
            return PANEL_RGB
        return tunnel_rgb


async def generate_clock(clock_wire):
    while True:
        clock_wire.value = 0
        await Timer(5, unit="ns")
        clock_wire.value = 1
        await Timer(5, unit="ns")


def set_tunnel(dut, rgb, ad, hs, vs):
    dut.tunnel_red.value, dut.tunnel_green.value, dut.tunnel_blue.value = rgb
    dut.tunnel_active_draw.value = ad
    dut.tunnel_h_sync.value = hs
    dut.tunnel_v_sync.value = vs


def set_bands(dut, smooth, raw):
    dut.smooth_bass.value, dut.smooth_mid.value, dut.smooth_treble.value = smooth
    dut.raw_bass.value, dut.raw_mid.value, dut.raw_treble.value = raw


async def reset(dut):
    dut.rst.value = 1
    dut.new_frame.value = 0
    dut.h_count.value = 0
    dut.v_count.value = 0
    set_bands(dut, (0, 0, 0), (0, 0, 0))
    set_tunnel(dut, (0, 0, 0), 0, 0, 0)
    for _ in range(3):
        await FallingEdge(dut.clk)
    dut.rst.value = 0
    for _ in range(IN_DELAY + 2):
        await FallingEdge(dut.clk)


def outputs(dut):
    return ((int(dut.red.value), int(dut.green.value), int(dut.blue.value)),
            (int(dut.out_active_draw.value), int(dut.out_h_sync.value), int(dut.out_v_sync.value)))


async def latch(dut, model, smooth, raw):
    # values only take effect on new_frame
    set_bands(dut, smooth, raw)
    dut.new_frame.value = 1
    await FallingEdge(dut.clk)
    dut.new_frame.value = 0
    model.new_frame(smooth, raw)


async def stream(dut, model, pixels):
    # each pixel is one per clock
    history = []
    for k, p in enumerate(pixels + [(0, 0, (0, 0, 0), 0, 0, 0)] * H_LATENCY):
        h, v, trgb, ad, hs, vs = p
        dut.h_count.value = h
        dut.v_count.value = v
        set_tunnel(dut, trgb, ad, hs, vs)
        history.append(p)
        await FallingEdge(dut.clk)
        j = k - H_LATENCY
        if j < 0:
            continue
        h_j, v_j = history[j][0], history[j][1]
        _, _, trgb_k, ad_k, hs_k, vs_k = history[k - T_LATENCY]
        exp_rgb = model.pixel(h_j, v_j, trgb_k, ad_k)
        got_rgb, got_sync = outputs(dut)
        assert got_rgb == exp_rgb, f"({h_j},{v_j}): got {got_rgb}, expected {exp_rgb}"
        assert got_sync == (ad_k, hs_k, vs_k), f"sync: got {got_sync}, expected {(ad_k, hs_k, vs_k)}"


def column_scan(h, trgb=(10, 20, 30)):
    # every row of the panel at one column
    # tunnel color held constant
    return [(h, v, trgb, 1, 0, 0) for v in range(420, 708)]


async def start(dut):
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    return Model()


@cocotb.test()
async def test_passthrough(dut):
    # outside the panel the tunnel pixel and syncs pass through one cycle later
    model = await start(dut)
    random.seed(7)
    pixels = []
    for _ in range(300):
        h, v = random.randint(0, 1279), random.randint(0, 719)
        if 16 <= h <= 135 and 424 <= v <= 703:
            h += 200
        pixels.append((h, v, tuple(random.randint(0, 255) for _ in range(3)),
                       random.randint(0, 1), random.randint(0, 1), random.randint(0, 1)))
    await stream(dut, model, pixels)


@cocotb.test()
async def test_meter_heights(dut):
    # bar height in pixels equals the smoothed value
    # tick sits at the raw value
    model = await start(dut)
    await latch(dut, model, (200, 100, 0), (120, 250, 30))
    for h in [40, 76, 112, 20, 58, 130]: # bass, mid, treble columns, then panel gaps
        await stream(dut, model, column_scan(h))

    # count the bass bar directly
    # 200 coloured rows ending at row 691
    bar_rows = [v for v in range(424, 704)
                if model.pixel(40, v, (0, 0, 0), 1) == BASS_RGB]
    assert len(bar_rows) == 200 - 2 and bar_rows[-1] == BASE_Y - 1


@cocotb.test()
async def test_extremes(dut):
    # 0 draws no bar
    # 255 draws the full meter
    model = await start(dut)
    await latch(dut, model, (0, 255, 128), (0, 255, 128))
    for h in [40, 76, 112]:
        await stream(dut, model, column_scan(h))


@cocotb.test()
async def test_latch_only_on_new_frame(dut):
    # changing the inputs without new_frame must not change the meters
    model = await start(dut)
    await latch(dut, model, (50, 60, 70), (80, 90, 100))
    set_bands(dut, (255, 255, 255), (0, 0, 0)) # model keeps the old vals
    for h in [40, 76, 112]:
        await stream(dut, model, column_scan(h))
    await latch(dut, model, (255, 255, 255), (0, 0, 0))
    await stream(dut, model, column_scan(40))


@cocotb.test()
async def test_blanking(dut):
    # tunnel_active_draw low gives black even inside the panel
    model = await start(dut)
    await latch(dut, model, (200, 200, 200), (100, 100, 100))
    pixels = [(h, 600, (255, 255, 255), 0, 1, 0) for h in range(10, 140)]
    await stream(dut, model, pixels)


@cocotb.test()
async def test_random(dut):
    # random latched values
    # random pixels in and around the panel
    model = await start(dut)
    random.seed(8)
    for _ in range(10):
        await latch(dut, model, [random.randint(0, 255) for _ in range(3)],
                    [random.randint(0, 255) for _ in range(3)])
        pixels = [(random.randint(0, 160), random.randint(400, 719),
                   tuple(random.randint(0, 255) for _ in range(3)),
                   random.randint(0, 1), random.randint(0, 1), random.randint(0, 1))
                  for _ in range(200)]
        await stream(dut, model, pixels)


def band_overlay_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "band_overlay.sv"]
    hdl_toplevel = "band_overlay"
    build_test_args = ["-Wall"]
    parameters = {"IN_DELAY": IN_DELAY}
    sys.path.append(str(proj_path / "sim"))
    runner = get_runner(sim)
    runner.build(
        sources=sources,
        hdl_toplevel=hdl_toplevel,
        always=True,
        build_args=build_test_args,
        parameters=parameters,
        timescale=('1ns', '1ps'),
        waves=True
    )
    run_test_args = []
    runner.test(
        hdl_toplevel=hdl_toplevel,
        test_module=test_file,
        test_args=run_test_args,
        waves=True
    )


if __name__ == "__main__":
    band_overlay_runner()
