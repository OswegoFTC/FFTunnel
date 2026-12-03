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
    dut.power_in.value = 0
    dut.bin_in.value = 0
    dut.power_valid.value = 0
    dut.bar_ready.value = 0

    for _ in range(3):
        await FallingEdge(dut.clk)

    assert int(dut.bar_valid.value) == 0
    assert int(dut.power_ready.value) == 0
    dut.rst.value = 0


async def check_bar(dut, bin_number, power, height):
    dut.bar_ready.value = 1
    dut.power_valid.value = 1
    dut.bin_in.value = bin_number
    dut.power_in.value = power

    await Timer(1, unit="ns")
    assert int(dut.power_ready.value) == 1

    await FallingEdge(dut.clk)
    if bin_number >= 1 and bin_number <= 64:
        assert int(dut.bar_valid.value) == 1
        assert int(dut.bar_index.value) == bin_number - 1
        assert int(dut.bar_height.value) == height
    else:
        assert int(dut.bar_valid.value) == 0

    dut.power_valid.value = 0

    await FallingEdge(dut.clk)
    assert int(dut.bar_valid.value) == 0


@cocotb.test()
async def test_one(dut):
    # test a few bins and heights
    cocotb.start_soon(generate_clock(dut.clk))
    await reset(dut)

    await check_bar(dut, 1, 0, 0)
    await check_bar(dut, 2, 20 << 38, 20)
    await check_bar(dut, 64, 100 << 38, 100)
    await check_bar(dut, 1, (1 << 38) - 1, 0)
    await check_bar(dut, 1, 255 << 38, 255)
    await check_bar(dut, 64, 256 << 38, 255)
    await check_bar(dut, 0, 100 << 38, 0)
    await check_bar(dut, 65, 100 << 38, 0)


def spectrum_bars_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "spectrum_bars.sv"]
    hdl_toplevel = "spectrum_bars"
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
    spectrum_bars_runner()
