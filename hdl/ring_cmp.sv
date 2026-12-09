`timescale 1ns / 1ps
`default_nettype none

module ring_cmp (
    input  wire       clk,
    input  wire [5:0] q,
    input  wire [5:0] thickness,
    output logic      ring_on
);

    always_ff @(posedge clk) begin
        ring_on <= (q < thickness);
    end

endmodule

`default_nettype wire
