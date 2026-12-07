import cocotb
import os
import sys
import random
from pathlib import Path
from cocotb.triggers import Timer, FallingEdge
from cocotb_tools.runner import get_runner


test_file = os.path.basename(__file__).replace(".py", "")

SHIFT = 4
ATTACK = 1
RELEASE = 3

def scale(energy):
    return min(energy >> SHIFT, 255)


def atk_rel(smooth, level):
    if level > smooth:
        step = (level - smooth) >> ATTACK
        return smooth + max(step, 1)
    if level < smooth:
        step = (smooth - level) >> RELEASE
        return smooth - max(step, 1)
    return smooth


class Model:
    def __init__(self):
        self.smooth = [0, 0, 0]   # bass, mid, treble

    def frame(self, bass, mid, treble):
        energies = [bass, mid, treble]
        self.smooth = [atk_rel(self.smooth[i], scale(energies[i])) for i in range(3)]
        return self.smooth


async def generate_clock(clock_wire):
    while True:
        clock_wire.value = 0
        await Timer(5, unit="ns")
        clock_wire.value = 1
        await Timer(5, unit="ns")


async def reset(dut):
    dut.rst.value = 1
    dut.bass_energy.value = 0
    dut.mid_energy.value = 0
    dut.treble_energy.value = 0
    dut.features_valid.value = 0

    for _ in range(3):
        await FallingEdge(dut.clk)

    dut.rst.value = 0
    assert int(dut.smooth_bass.value) == 0
    assert int(dut.smooth_mid.value) == 0
    assert int(dut.smooth_treble.value) == 0


def outputs(dut):
    return [int(dut.smooth_bass.value), int(dut.smooth_mid.value), int(dut.smooth_treble.value)]


async def send_frame(dut, model, bass, mid, treble):
    dut.bass_energy.value = bass
    dut.mid_energy.value = mid
    dut.treble_energy.value = treble
    dut.features_valid.value = 1
    await FallingEdge(dut.clk)
    dut.features_valid.value = 0

    expected = model.frame(bass, mid, treble)
    assert outputs(dut) == expected, \
        f"inputs {bass} {mid} {treble}: got {outputs(dut)}, expected {expected}"

    dut.bass_energy.value = random.randint(0, 4095)
    dut.mid_energy.value = random.randint(0, 4095)
    dut.treble_energy.value = random.randint(0, 4095)
    for _ in range(10):
        await FallingEdge(dut.clk)
        assert outputs(dut) == expected, "output changed without features_valid"

    return expected


async def start(dut):
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    return Model()



@cocotb.test()
async def test_silence(dut):
    # silence stays at 0
    model = await start(dut)
    for _ in range(10):
        assert await send_frame(dut, model, 0, 0, 0) == [0, 0, 0]


@cocotb.test()
async def test_step_up_and_down(dut):
    # rises fast then clips at 255 then falls slowly then reaches 0
    model = await start(dut)

    rise = []
    for _ in range(15):
        out = await send_frame(dut, model, 4095, 2000, 800)
        rise.append(out[0])
    assert rise[0] == 127
    assert rise[-1] == 255
    assert out == [255, 125, 50]

    previous = 255
    for _ in range(60):
        out = await send_frame(dut, model, 0, 0, 0)
        drop = previous - out[0]
        assert drop <= (255 >> RELEASE) + 1, f"dropped {drop} in one frame (flicker)"
        previous = out[0]
    assert out == [0, 0, 0]  # fully back to silence


@cocotb.test()
async def test_click_train(dut):
    # one loud frame every 20 frames
    # jump up, smooth fade, no flicker
    model = await start(dut)
    for i in range(80):
        bass = 4095 if i % 20 == 0 else 0
        await send_frame(dut, model, bass, 0, 0)


@cocotb.test()
async def test_fast_kicks(dut):
    # kick every 4 frames over steady background
    model = await start(dut)
    for i in range(40):
        bass = 3000 if i % 4 == 0 else 200
        await send_frame(dut, model, bass, 1500, 400)


@cocotb.test()
async def test_random(dut):
    # 200 random frames then silence bring everything to 0
    model = await start(dut)
    random.seed(1)
    for _ in range(200):
        await send_frame(dut, model, random.randint(0, 4095),
                         random.randint(0, 4095), random.randint(0, 4095))
    for _ in range(60):
        out = await send_frame(dut, model, 0, 0, 0)
    assert out == [0, 0, 0]


def feature_smoothing_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "scale_level.sv",
               proj_path / "hdl" / "atk_rel.sv",
               proj_path / "hdl" / "feature_smoothing.sv"]
    hdl_toplevel = "feature_smoothing"
    build_test_args = ["-Wall"]
    parameters = {"SHIFT": SHIFT, "ATTACK": ATTACK, "RELEASE": RELEASE}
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
    feature_smoothing_runner()
