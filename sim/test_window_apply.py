import cocotb
import os
import sys
import numpy as np
from pathlib import Path
from cocotb.triggers import Timer, FallingEdge
from cocotb_tools.runner import get_runner


test_file = os.path.basename(__file__).replace(".py", "")


async def generate_clock(clock_wire):
    while True:
        clock_wire.value = 0
        await Timer(5, unit="ns")
        clock_wire.value = 1
        await Timer(5, unit="ns")


async def reset(dut):
    dut.rst.value = 1
    dut.sample_valid.value = 0
    dut.sample_last.value = 0
    dut.sample_in.value = 0
    dut.tready.value = 0
    for _ in range(3):
        await FallingEdge(dut.clk)
    assert int(dut.tvalid.value) == 0
    dut.rst.value = 0


async def check_frame(dut, sample):
    window = np.hanning(1024)
    coefficients = np.rint(window * 32767).astype(int)
    dut.tready.value = 1

    # send one sample, then wait for its result
    for n in range(1024):
        dut.sample_in.value = sample & 0xFFFF
        dut.sample_valid.value = 1
        dut.sample_last.value = int(n == 1023)
        await Timer(1, unit="ns")
        assert int(dut.sample_ready.value) == 1
        await FallingEdge(dut.clk)
        dut.sample_valid.value = 0
        dut.sample_last.value = 0

        for _ in range(10):
            await Timer(1, unit="ns")
            if int(dut.tvalid.value):
                break
            await FallingEdge(dut.clk)
        assert int(dut.tvalid.value) == 1, "no result"

        expected = (sample * int(coefficients[n])) >> 15
        assert int(dut.tdata.value) == (expected & 0xFFFF), f"wrong sample at {n}"
        assert int(dut.tlast.value) == (n == 1023)
        await FallingEdge(dut.clk)

    for _ in range(5):
        await FallingEdge(dut.clk)
        assert int(dut.tvalid.value) == 0, "extra result"


@cocotb.test()
async def test_one(dut):
    # constant input to see the window shape
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    await check_frame(dut, 20000)
    await check_frame(dut, -20000)


@cocotb.test()
async def test_two(dut):
    # stop the output, then let the waiting samples through
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    dut.sample_in.value = 20000
    dut.sample_valid.value = 1
    for _ in range(4):
        await Timer(1, unit="ns")
        assert int(dut.sample_ready.value) == 1
        await FallingEdge(dut.clk)
    dut.sample_valid.value = 0

    saved_data = int(dut.tdata.value)
    for _ in range(10):
        await FallingEdge(dut.clk)
        assert int(dut.tvalid.value) == 1
        assert int(dut.tdata.value) == saved_data
        assert int(dut.tlast.value) == 0
        assert int(dut.sample_ready.value) == 0

    dut.tready.value = 1
    received = 0
    for _ in range(15):
        await Timer(1, unit="ns")
        if int(dut.tvalid.value):
            assert received < 4, "extra result"
            assert int(dut.tlast.value) == 0
            received += 1
        await FallingEdge(dut.clk)
    assert received == 4


@cocotb.test()
async def test_three(dut):
    # reset with samples still waiting, then start a new frame
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    
    dut.sample_in.value = 12345
    dut.sample_valid.value = 1
    
    for _ in range(4):
        await FallingEdge(dut.clk)
        
    assert int(dut.tvalid.value) == 1
    await reset(dut)
    dut.tready.value = 1
    
    for _ in range(10):
        await FallingEdge(dut.clk)
        assert int(dut.tvalid.value) == 0, "old sample after reset"
        
    await check_frame(dut, 10000)


def window_apply_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "window_apply.sv",
               proj_path / "hdl" / "xilinx_single_port_ram_read_first.v"]
    hdl_toplevel = "window_apply"
    build_test_args = ["-Wall"]
    parameters = {"COEFF_FILE": f'"{proj_path / "data/hann_1024_q15.mem"}"'}
    sys.path.append(str(proj_path / "sim"))
    runner = get_runner(sim)
    runner.build(
        sources=sources,
        hdl_toplevel=hdl_toplevel,
        always=True,
        build_args=build_test_args,
        parameters=parameters,
        timescale = ('1ns','1ps'),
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
    window_apply_runner()
