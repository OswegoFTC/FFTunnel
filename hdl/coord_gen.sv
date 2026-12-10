`timescale 1ns / 1ps
`default_nettype none

// pixels offset from the center (640, 360)
// dy is negative above center
module coord_gen (
    input  wire               clk,
    input  wire        [10:0] h_count,
    input  wire        [9:0]  v_count,
    input wire [1:0] impact,

    output logic signed [11:0] dx,
    output logic signed [11:0] dy
);

    logic signed [11:0] center_x;
    logic signed [11:0] center_y;
    always_comb begin
        case (impact)
            2: begin
                center_x = 644;
                center_y = 358;
            end
            1: begin
                center_x = 638;
                center_y = 361;
            end
            default: begin
                center_x = 640;
                center_y = 360;
            end
        endcase
    end

    always_ff @(posedge clk) begin
        dx <= $signed({1'b0, h_count}) - center_x;
        dy <= $signed({2'b0, v_count}) - center_y;
    end

endmodule

`default_nettype wire
