`timescale 1ns / 1ps
`default_nettype none

// Every time valid pulses smooth moves part of the way toward level
// rising: smooth += (level - smooth) >> ATTACK
// falling: smooth -= (smooth - level) >> RELEASE
module atk_rel #(
    parameter ATTACK  = 1,       // move 1/2 of the gap per update when rising
    parameter RELEASE = 3        // move 1/8 of the gap per update when falling
) (
    input  wire        clk,
    input  wire        rst,
    input  wire  [7:0] level,
    input  wire        valid,
    output logic [7:0] smooth
);

    logic [7:0] up_gap, down_gap;
    logic [7:0] up_step, down_step;

    assign up_gap    = level - smooth;      // only used when level > smooth
    assign down_gap  = smooth - level;      // only used when level < smooth
    assign up_step   = ((up_gap   >> ATTACK)  == 0) ? 8'd1 : (up_gap   >> ATTACK);
    assign down_step = ((down_gap >> RELEASE) == 0) ? 8'd1 : (down_gap >> RELEASE);

    always_ff @(posedge clk) begin
        if (rst) begin
            smooth <= 8'd0;
        end else if (valid) begin
            if (level > smooth)      smooth <= smooth + up_step;
            else if (level < smooth) smooth <= smooth - down_step;
        end
    end

endmodule

`default_nettype wire
