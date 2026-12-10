`timescale 1ns / 1ps
`default_nettype none

// more treble -> brighter rings
// treble 0..255 -> brightness 128..255
module bright_map (
    input  wire  [7:0] treble_q,
    output logic [7:0] brightness,
    output logic [7:0] tint_red,
    output logic [7:0] tint_green
);
// Purple rgb --> 192, 96, 255
// Sky Blue rgb -> 96, 208, 255
    assign brightness = 8'd128 + (treble_q >> 1);
    // t is treble level
    assign tint_red   = 8'd192 - ((treble_q >> 2) + (treble_q >> 3)); // red = 192 - 3t/8   = 192 - ((t >> 2) + (t >> 3))
    assign tint_green = 8'd96  + ((treble_q >> 1) - (treble_q >> 4)); // green = 96 + 7t/16  =  96 + ((t >> 1) - (t >> 4))
    // blue always 100%
endmodule

`default_nettype wire
