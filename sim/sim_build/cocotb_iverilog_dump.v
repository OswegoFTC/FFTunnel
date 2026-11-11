module cocotb_iverilog_dump();
initial begin
    string dumpfile_path;    if ($value$plusargs("dumpfile_path=%s", dumpfile_path)) begin
        $dumpfile(dumpfile_path);
    end else begin
        $dumpfile("/home/dth/workspace/6.2050/fa26-6205-team55/sim/sim_build/sample_buffer.fst");
    end
    $dumpvars(0, sample_buffer);
end
endmodule
