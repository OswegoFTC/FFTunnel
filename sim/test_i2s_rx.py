
import os
from pathlib import Path

import cocotb
from cocotb.triggers import Timer, RisingEdge
from cocotb_tools.runner import get_runner

test_file = Path(__file__).stem


async def generate_clock(clock_wire):
    while True:
        clock_wire.value = 0
        await Timer(5, unit="ns")
        clock_wire.value = 1
        await Timer(5, unit="ns")


async def send_channel(dut, left, sample):
    # reverse because we need MSB first
    
    bits = [0] + [(sample >> i) & 1 for i in range(23, -1, -1)] + [0] * 7

    for bit in bits:
        dut.sclk.value = 0
        dut.lrck.value = 0 if left else 1
        dut.sdin.value = bit
        await Timer(160, unit="ns")

        dut.sclk.value = 1
        await Timer(160, unit="ns")

    dut.sclk.value = 0


@cocotb.test()
async def test_i2s_rx(dut):
    cocotb.start_soon(generate_clock(dut.clk))

    dut.rst.value = 1
    dut.sclk.value = 0
    dut.lrck.value = 1
    dut.sdin.value = 0

    await Timer(10, unit="ns")
    dut.rst.value = 0
    await Timer(10, unit="ns")

    observed = []

    async def monitor():
        while True:
            await RisingEdge(dut.clk)
            await Timer(1, unit="ns")

            if int(dut.data_valid.value):
                observed.append(int(dut.data_out.value) & 0xFFFF)

    watcher = cocotb.start_soon(monitor())

    # ill send both left and right channels for testing but should only pick up left right now
    await send_channel(dut, False, 0x654321)
    await send_channel(dut, True, 0x123456)
    await send_channel(dut, False, 0xABCDEF)
    await send_channel(dut, True, 0xFEDCBA)

    await Timer(10, unit="ns")
    watcher.cancel()

    assert observed == [0x1234, 0xFEDC], (
        f"Expected [0x1234, 0xFEDC], got {[hex(x) for x in observed]}"
    )

    dut._log.info("I2S receiver test passed")


def i2s_rx_runner():
    project_root = Path(__file__).resolve().parent.parent
    runner = get_runner(os.getenv("SIM", "icarus"))

    runner.build(
        sources=[str(project_root / "hdl" / "i2s_rx.sv")],
        hdl_toplevel="i2s_rx",
        always=True,
        timescale=("1ns", "1ps"),
        build_args=["-g2012"],
    )

    runner.test(
        hdl_toplevel="i2s_rx",
        test_module=test_file
    )


if __name__ == "__main__":
    i2s_rx_runner()
