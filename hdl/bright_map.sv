`timescale 1ns / 1ps
`default_nettype none

// more treble -> brighter rings
// treble 0..255 -> brightness 128..255
module bright_map (
    input  wire  [7:0] treble_q,
    output logic [7:0] brightness
);
    assign brightness = 8'd128 + (treble_q >> 1);
endmodule

`default_nettype wire
