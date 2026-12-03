import cocotb
import os
import sys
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
    dut.real_in.value = 0
    dut.imag_in.value = 0
    dut.bin_in.value = 0
    dut.fft_valid.value = 0
    dut.fft_last.value = 0
    dut.power_ready.value = 0
    
    for _ in range(3):
        await FallingEdge(dut.clk)
        
    assert int(dut.power_valid.value) == 0
    assert int(dut.fft_ready.value) == 0
    dut.rst.value = 0


async def check_sample(dut, real, imag, index, last):
    dut.power_ready.value = 1
    dut.real_in.value = real
    dut.imag_in.value = imag
    dut.bin_in.value = index
    dut.fft_last.value = last
    dut.fft_valid.value = 1
    
    await Timer(1, unit="ns")
    assert int(dut.fft_ready.value) == 1
    
    await FallingEdge(dut.clk)
    assert int(dut.power_valid.value) == 0
    
    dut.fft_valid.value = 0
    dut.fft_last.value = 0
    
    await FallingEdge(dut.clk)
    assert int(dut.power_valid.value) == 1
    assert int(dut.power_out.value) == real * real + imag * imag
    assert int(dut.bin_out.value) == index
    assert int(dut.power_last.value) == last
    
    await FallingEdge(dut.clk)
    assert int(dut.power_valid.value) == 0


@cocotb.test()
async def test_one(dut):
    # just test some numbers
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    await check_sample(dut, 0, 0, 0, 0)
    await check_sample(dut, 3, -4, 1, 0)
    await check_sample(dut, -5, 12, 64, 0)
    await check_sample(dut, (1 << 26) - 1, (1 << 26) - 1, 1022, 0)
    await check_sample(dut, -(1 << 26), -(1 << 26), 1023, 1)


@cocotb.test()
async def test_two(dut):
    # reset while both stages have data
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)
    
    dut.real_in.value = 10
    dut.imag_in.value = 20
    dut.fft_valid.value = 1
    dut.fft_last.value = 1
    
    for _ in range(2):
        await FallingEdge(dut.clk)
    assert int(dut.power_valid.value) == 1
    
    await reset(dut)
    dut.power_ready.value = 1
    
    for _ in range(3):
        await FallingEdge(dut.clk)
        assert int(dut.power_valid.value) == 0
        assert int(dut.power_last.value) == 0
    
    await check_sample(dut, 8, -6, 0, 0)


def fft_magnitude_squared_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "fft_magnitude_squared.sv"]
    hdl_toplevel = "fft_magnitude_squared"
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
    fft_magnitude_squared_runner()
