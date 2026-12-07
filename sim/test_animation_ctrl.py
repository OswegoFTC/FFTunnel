import cocotb
import os
import sys
import random
from pathlib import Path
from cocotb.triggers import Timer, FallingEdge
from cocotb_tools.runner import get_runner


test_file = os.path.basename(__file__).replace(".py", "")


class Model:
    def __init__(self):
        self.phase = 0
        self.bass = 0
        self.mid = 0
        self.treble = 0

    def new_frame(self, speed, bass, mid, treble):
        # frame_latch + phase_acc update on new_frame
        self.phase = (self.phase + speed) % 64
        self.bass, self.mid, self.treble = bass, mid, treble

    def outputs(self):
        push = self.bass >> 3                       # push_map
        thickness = 4 + (self.mid >> 3)             # thick_map
        brightness = 128 + (self.treble >> 1)       # bright_map
        offset = (self.phase + push) % 64           # offset_add
        return [offset, thickness, brightness]



async def generate_clock(clock_wire):
    while True:
        clock_wire.value = 0
        await Timer(5, unit="ns")
        clock_wire.value = 1
        await Timer(5, unit="ns")


async def reset(dut):
    dut.rst.value = 1
    dut.new_frame.value = 0
    dut.speed.value = 0
    dut.smooth_bass.value = 0
    dut.smooth_mid.value = 0
    dut.smooth_treble.value = 0

    for _ in range(3):
        await FallingEdge(dut.clk)

    dut.rst.value = 0
    assert outputs(dut) == [0, 4, 128]


def outputs(dut):
    return [int(dut.offset.value), int(dut.thickness.value), int(dut.brightness.value)]


def set_inputs(dut, speed, bass, mid, treble):
    dut.speed.value = speed
    dut.smooth_bass.value = bass
    dut.smooth_mid.value = mid
    dut.smooth_treble.value = treble


async def frame(dut, model, speed, bass, mid, treble):
    # set the inputs then pulse new_frame for one clock then check the outputs
    set_inputs(dut, speed, bass, mid, treble)
    dut.new_frame.value = 1
    await FallingEdge(dut.clk)
    dut.new_frame.value = 0

    model.new_frame(speed, bass, mid, treble)
    expected = model.outputs()
    assert outputs(dut) == expected, \
        f"speed {speed} bass {bass} mid {mid} treble {treble}: got {outputs(dut)}, expected {expected}"

    # inputs keep changing but outputs should stay
    for _ in range(10):
        set_inputs(dut, random.randint(0, 15), random.randint(0, 255),
                   random.randint(0, 255), random.randint(0, 255))
        await FallingEdge(dut.clk)
        assert outputs(dut) == expected, "output changed without new_frame"

    return expected


async def start(dut):
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    return Model()


@cocotb.test()
async def test_mappings(dut):
    # check values at 0, middle and max
    model = await start(dut)
    assert await frame(dut, model, 0, 0, 0, 0) == [0, 4, 128]
    assert await frame(dut, model, 0, 128, 128, 128) == [16, 20, 192]
    assert await frame(dut, model, 0, 255, 255, 255) == [31, 35, 255]


@cocotb.test()
async def test_phase_and_wrap(dut):
    # phase advances by speed and wrap at 64
    model = await start(dut)
    for f in range(1, 14):
        out = await frame(dut, model, 5, 0, 0, 0)
        assert out[0] == (5 * f) % 64
    assert out[0] == 1

    # speed 0 rings stop
    for _ in range(3):
        assert (await frame(dut, model, 0, 0, 0, 0))[0] == 1


@cocotb.test()
async def test_kick_push(dut):
    # a kick pushes rings out but they settle back to phase
    model = await start(dut)
    for _ in range(4):
        await frame(dut, model, 15, 0, 0, 0)          # phase = 60
    assert (await frame(dut, model, 0, 255, 0, 0))[0] == (60 + 31) % 64   # wraps to 27
    assert (await frame(dut, model, 0, 8, 0, 0))[0] == 61
    assert (await frame(dut, model, 0, 0, 0, 0))[0] == 60


@cocotb.test()
async def test_random(dut):
    # 200 random frames
    model = await start(dut)
    random.seed(2)
    for _ in range(200):
        await frame(dut, model, random.randint(0, 15), random.randint(0, 255),
                    random.randint(0, 255), random.randint(0, 255))


def animation_ctrl_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "frame_latch.sv",
               proj_path / "hdl" / "phase_acc.sv",
               proj_path / "hdl" / "push_map.sv",
               proj_path / "hdl" / "thick_map.sv",
               proj_path / "hdl" / "bright_map.sv",
               proj_path / "hdl" / "offset_add.sv",
               proj_path / "hdl" / "animation_ctrl.sv"]
    hdl_toplevel = "animation_ctrl"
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
    animation_ctrl_runner()
