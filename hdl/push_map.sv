`timescale 1ns / 1ps
`default_nettype none

// more bass -> bigger outward push of the rings
// bass 0..255 -> push 0..31 px
module push_map (
    input  wire  [7:0] bass_q,
    output logic [5:0] push
);
    assign push = bass_q >> 3;
endmodule

`default_nettype wire
