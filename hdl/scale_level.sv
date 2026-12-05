`timescale 1ns / 1ps
`default_nettype none

module scale_level #(
    parameter SHIFT = 4          // 12-bit -> 8-bit with no clipping when SHIFT = 4
) (
    input  wire  [11:0] energy,
    output logic [7:0]  level
);

    logic [11:0] shifted;
    assign shifted = energy >> SHIFT; // shift right by SHIFT


    always_comb begin.                // cap at 255 so a loud song can't overflow
        if (shifted > 12'd255) level = 8'd255;
        else                   level = shifted[7:0];
    end

endmodule

`default_nettype wire
