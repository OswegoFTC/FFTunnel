`timescale 1ns / 1ps
`default_nettype none

// more mid -> thicker rings
// mid 0..255 -> thickness 4..35 px
module thick_map (
    input  wire  [7:0] mid_q,
    output logic [5:0] thickness
);
    assign thickness = 6'd4 + (mid_q >> 3);
endmodule

`default_nettype wire
