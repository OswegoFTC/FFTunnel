import cocotb
import os
import sys
import random
from pathlib import Path
from cocotb.triggers import Timer, FallingEdge
from cocotb_tools.runner import get_runner


test_file = os.path.basename(__file__).replace(".py", "")

LATENCY = 4


def ring_on(h, v, offset, thickness, cx=640, cy=360):
    dx = h - cx                                  # coord_gen
    dy = v - cy
    r = max(abs(dx), abs(dy)) & 0x7FF            # abs_max
    q = ((r & 63) - offset) % 64                 # ring_pos
    return q < thickness                         # ring_cmp


def ring_color(level, tint_red, tint_green):
    # red/green are tint * level / 256, blue is level
    return ((tint_red * level) >> 8, (tint_green * level) >> 8, level)


class Model:
    def __init__(self):
        self.loud_armed = 1
        self.impact = 0

    def new_frame(self, bass):
        # impact part of the hit logic in tunnel_renderer
        old_armed = self.loud_armed
        if bass < 40:
            self.loud_armed = 1
        if old_armed and bass >= 192:
            self.loud_armed = 0
            self.impact = 2
        elif self.impact != 0:
            self.impact -= 1

    def center(self):
        # coord_gen moves the center during an impact
        return {2: (644, 358), 1: (638, 361)}.get(self.impact, (640, 360))

    def flash(self):
        return self.impact == 2


async def generate_clock(clock_wire):
    while True:
        clock_wire.value = 0
        await Timer(5, unit="ns")
        clock_wire.value = 1
        await Timer(5, unit="ns")


def set_pixel(dut, h, v, ad, hs, vs):
    dut.h_count.value = h
    dut.v_count.value = v
    dut.active_draw.value = ad
    dut.h_sync.value = hs
    dut.v_sync.value = vs


def set_params(dut, offset, thickness, brightness, tint_red, tint_green):
    dut.offset.value = offset
    dut.thickness.value = thickness
    dut.brightness.value = brightness
    dut.tint_red.value = tint_red
    dut.tint_green.value = tint_green


async def reset(dut):
    dut.rst.value = 1
    dut.new_frame.value = 0
    dut.bass.value = 0
    dut.mid.value = 0
    dut.treble.value = 0
    set_params(dut, 0, 8, 128, 192, 96)
    set_pixel(dut, 0, 0, 0, 0, 0)
    for _ in range(3):
        await FallingEdge(dut.clk)
    dut.rst.value = 0
    for _ in range(LATENCY + 2):  # fill the pipeline with known values
        await FallingEdge(dut.clk)


def rgb(dut):
    return (int(dut.red.value), int(dut.green.value), int(dut.blue.value))


def syncs(dut):
    return (int(dut.out_active_draw.value), int(dut.out_h_sync.value), int(dut.out_v_sync.value))


async def stream(dut, model, pixels, params, check_off_ring=True):
    # drive one pixel per clock and check every output against model
    offset, thickness, brightness, tint_red, tint_green = params
    set_params(dut, *params)
    cx, cy = model.center()
    level = 255 if model.flash() else brightness
    history = []
    flushed = pixels + [(0, 0, 0, 0, 0)] * LATENCY
    for k, p in enumerate(flushed):
        set_pixel(dut, *p)
        history.append(p)
        await FallingEdge(dut.clk)
        j = k - LATENCY
        if j < 0:
            continue
        h, v, ad, hs, vs = history[j]
        assert syncs(dut) == (ad, hs, vs), f"sync for pixel {j}: got {syncs(dut)}, expected {(ad, hs, vs)}"
        on = ring_on(h, v, offset, thickness, cx, cy)
        if not ad:
            assert rgb(dut) == (0, 0, 0), f"({h},{v}) blanking: got {rgb(dut)}"
        elif on:
            exp = ring_color(level, tint_red, tint_green)
            assert rgb(dut) == exp, f"({h},{v}) ring: got {rgb(dut)}, expected {exp}"
        elif check_off_ring:
            assert rgb(dut) == (0, 0, 0), f"({h},{v}) gap: got {rgb(dut)}, expected black"


async def pulse_new_frame(dut, model, bass):
    dut.bass.value = bass
    dut.new_frame.value = 1
    await FallingEdge(dut.clk)
    dut.new_frame.value = 0
    model.new_frame(bass)
    for _ in range(2):
        await FallingEdge(dut.clk)


def random_pixels(n, ad=1):
    return [(random.randint(0, 1279), random.randint(0, 719), ad,
             random.randint(0, 1), random.randint(0, 1)) for _ in range(n)]


async def start(dut):
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    return Model()


@cocotb.test()
async def test_worked_example(dut):
    model = await start(dut)
    params = (10, 8, 200, 192, 96)
    assert ring_on(906, 200, 10, 8) and not ring_on(900, 200, 10, 8)
    await stream(dut, model, [(906, 200, 1, 0, 0), (900, 200, 1, 0, 0)], params)
    # next frame offset 11 moves the ring one pixel out
    # 907 is on 906 is not
    await stream(dut, model, [(907, 200, 1, 0, 0), (906, 200, 1, 0, 0)], (11, 1, 200, 192, 96))


@cocotb.test()
async def test_sync_delay(dut):
    # active_draw, h_sync, v_sync come out 5 cycles later
    # blanked pixels are black
    model = await start(dut)
    random.seed(3)
    pixels = [(random.randint(0, 1649), random.randint(0, 749), random.randint(0, 1),
               random.randint(0, 1), random.randint(0, 1)) for _ in range(300)]
    pixels = [(h % 1280, v % 720, ad, hs, vs) for h, v, ad, hs, vs in pixels]
    await stream(dut, model, pixels, (0, 8, 128, 192, 96))


@cocotb.test()
async def test_scan_line(dut):
    # one full row through the center
    # rings and gaps alternate every 64 pixels
    model = await start(dut)
    pixels = [(h, 360, 1, 0, 0) for h in range(1280)]
    await stream(dut, model, pixels, (5, 20, 180, 192, 96))


@cocotb.test()
async def test_random_params(dut):
    # random offset, thickness, brightness and tint, random pixels
    model = await start(dut)
    random.seed(4)
    for _ in range(10):
        params = (random.randint(0, 63), random.randint(4, 35), random.randint(128, 255),
                  random.randint(96, 192), random.randint(96, 208))
        await stream(dut, model, random_pixels(200), params)


@cocotb.test()
async def test_impact_hysteresis(dut):
    # loud bass gives one impact
    # flash + shifted center for 2 frames, then normal
    # it cannot fire again until bass drops below 40
    model = await start(dut)
    random.seed(5)
    params = (10, 12, 128, 192, 96)
    expected_impacts = []
    for bass in [255, 255, 255, 255, 30, 255, 200]:
        await pulse_new_frame(dut, model, bass)
        expected_impacts.append(model.impact)
        await stream(dut, model, random_pixels(200), params, check_off_ring=False)
    assert expected_impacts == [2, 1, 0, 0, 0, 2, 1]


@cocotb.test()
async def test_quiet_bass_no_impact(dut):
    # bass under 192 never fires
    # no flash, no shake, no dots, so gaps stay black
    model = await start(dut)
    random.seed(6)
    params = (20, 10, 150, 192, 96)
    for bass in [0, 100, 191, 150, 30]:
        await pulse_new_frame(dut, model, bass)
        assert model.impact == 0
        await stream(dut, model, random_pixels(200), params, check_off_ring=True)


def tunnel_renderer_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "coord_gen.sv",
               proj_path / "hdl" / "abs_max.sv",
               proj_path / "hdl" / "ring_pos.sv",
               proj_path / "hdl" / "ring_cmp.sv",
               proj_path / "hdl" / "color_out.sv",
               proj_path / "hdl" / "tunnel_dot.sv",
               proj_path / "hdl" / "circle_ray.sv",
               proj_path / "hdl" / "circle_group.sv",
               proj_path / "hdl" / "tunnel_renderer.sv"]
    hdl_toplevel = "tunnel_renderer"
    build_test_args = ["-Wall"]
    parameters = {}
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
    tunnel_renderer_runner()
