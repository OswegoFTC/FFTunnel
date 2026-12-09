`timescale 1ns / 1ps
`default_nettype none

// where the pixel sits inside its ring
// q = (r - offset) mod 64
// As offset grows rings move outward
module ring_pos (
    input  wire        clk,
    input  wire [10:0] r,
    input  wire [5:0]  offset,
    output logic [5:0] q
);

    always_ff @(posedge clk) begin
        q <= r[5:0] - offset;
    end

endmodule

`default_nettype wire
