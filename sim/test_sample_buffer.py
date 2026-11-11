
import cocotb
import os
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


@cocotb.test()
async def test_sample_buffer(dut):
    cocotb.start_soon(generate_clock(dut.clk))

    # reset
    dut.rst.value = 1
    dut.sample_valid.value = 0
    dut.sample_in.value = 0
    dut.data_ready.value = 0

    for _ in range(5):
        await FallingEdge(dut.clk)

    dut.rst.value = 0
    await FallingEdge(dut.clk)

    # write thhrough 1024 samples
    samples = [i - 512 for i in range(1024)]

    for sample in samples:
        dut.sample_in.value = sample & 0xFFFF
        dut.sample_valid.value = 1
        await FallingEdge(dut.clk)

    dut.sample_valid.value = 0

    # read another 1024 samples
    dut.data_ready.value = 1
    received = []

    for cycle in range(3000): # use 3k here bc I have each sample needs two clock cycles
        await Timer(1, unit="ns")

        if int(dut.data_valid.value) == 1:
            raw = int(dut.data_out.value)
            
            # convert signed integer to normal
            value = raw if raw < 32768 else raw - 65536

            index = len(received)

            assert value == samples[index], (
                f"Sample {index}: expected {samples[index]}, got {value}"
            )

            assert int(dut.data_last.value) == (index == 1023), (
                f"Incorrect data_last at sample {index}"
            )

            received.append(value)

        await FallingEdge(dut.clk)

        if len(received) == 1024:
            break

    assert len(received) == 1024, (
        f"Expected 1024 samples, got {len(received)}"
    )

    dut._log.info("all 1024 samples are correct")


def sample_buffer_runner():
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent

    runner = get_runner(sim)

    runner.build(
        sources=[proj_path / "hdl" / "sample_buffer.sv"],
        hdl_toplevel="sample_buffer",
        always=True,
        build_args=["-Wall"],
        timescale=("1ns", "1ps"),
        waves=True
    )

    runner.test(
        hdl_toplevel="sample_buffer",
        test_module=test_file,
        waves=True
    )


if __name__ == "__main__":
    sample_buffer_runner()
