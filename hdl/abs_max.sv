`timescale 1ns / 1ps
`default_nettype none

// r = max(|dx|, |dy|)
// Points with the same r form a square around the center
module abs_max (
    input  wire               clk,
    input  wire signed [11:0] dx,
    input  wire signed [11:0] dy,
    output logic       [10:0] r
);

    logic [11:0] abs_dx, abs_dy;
    assign abs_dx = dx[11] ? -dx : dx;
    assign abs_dy = dy[11] ? -dy : dy;

    always_ff @(posedge clk) begin
        if (abs_dx > abs_dy) r <= abs_dx[10:0];
        else                 r <= abs_dy[10:0];
    end

endmodule

`default_nettype wire
