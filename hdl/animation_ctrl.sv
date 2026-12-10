`timescale 1ns / 1ps
`default_nettype none

// 74.25 MHz
// Turns the smoothed audio features into tunnel parameters
// updates only on new_frame so outputs are constant for whole frame
module animation_ctrl (
    input  wire        clk,
    input  wire        rst,
    input  wire        new_frame,
    input  wire  [3:0] speed,
    input  wire  [7:0] smooth_bass,
    input  wire  [7:0] smooth_mid,
    input  wire  [7:0] smooth_treble,

    output logic [5:0] offset,
    output logic [5:0] thickness,
    output logic [7:0] brightness,
    output logic [7:0] tint_red,
    output logic [7:0] tint_green
);

    logic [7:0] bass_q, mid_q, treble_q;
    logic [5:0] phase, push;

    frame_latch latch (
        .clk(clk), .rst(rst), .new_frame(new_frame),
        .bass(smooth_bass), .mid(smooth_mid), .treble(smooth_treble),
        .bass_q(bass_q), .mid_q(mid_q), .treble_q(treble_q));

    phase_acc phase_gen (
        .clk(clk), .rst(rst), .new_frame(new_frame),
        .speed(speed), .phase(phase));

    push_map   pm (.bass_q(bass_q),     .push(push));
    thick_map  tm (.mid_q(mid_q),       .thickness(thickness));
    bright_map bm (.treble_q(treble_q), .brightness(brightness), .tint_red(tint_red), .tint_green(tint_green));

    offset_add oa (.phase(phase), .push(push), .offset(offset));

endmodule

`default_nettype wire
