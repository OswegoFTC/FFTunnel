`timescale 1ns / 1ps
`default_nettype none

// offset = phase + push (mod 64).
// On a kick the rings jump outward
// as the bass fades they settle back
module offset_add (
    input  wire  [5:0] phase,
    input  wire  [5:0] push,
    output logic [5:0] offset
);
    assign offset = phase + push;   // 6 bit result wraps mod 64
endmodule

`default_nettype wire
