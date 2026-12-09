`timescale 1ns / 1ps
`default_nettype none

// pixels offset from the center (640, 360)
// dy is negative above center
module coord_gen (
    input  wire               clk,
    input  wire        [10:0] h_count,
    input  wire        [9:0]  v_count,
    output logic signed [11:0] dx,
    output logic signed [11:0] dy
);

    always_ff @(posedge clk) begin
        dx <= $signed({1'b0, h_count}) - 12'sd640;
        dy <= $signed({2'b0, v_count}) - 12'sd360;
    end

endmodule

`default_nettype wire
