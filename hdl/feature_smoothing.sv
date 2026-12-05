`timescale 1ns / 1ps
`default_nettype none

// The smoothers update once per features_valid pulse
module feature_smoothing #(
    parameter SHIFT   = 4,
    parameter ATTACK  = 1,       // atk_rel rise speed (bigger = slower)
    parameter RELEASE = 3        // atk_rel fall speed (bigger = slower)
) (
    input  wire        clk,
    input  wire        rst,
    input  wire [11:0] bass_energy,
    input  wire [11:0] mid_energy,
    input  wire [11:0] treble_energy,
    input  wire        features_valid,

    output logic [7:0] smooth_bass,
    output logic [7:0] smooth_mid,
    output logic [7:0] smooth_treble
);

    logic [7:0] bass_level, mid_level, treble_level;

    // 12-bit energy -> 8-bit level
    scale_level #(.SHIFT(SHIFT)) scale_bass (
        .energy(bass_energy), .level(bass_level));
    scale_level #(.SHIFT(SHIFT)) scale_mid (
        .energy(mid_energy), .level(mid_level));
    scale_level #(.SHIFT(SHIFT)) scale_treble (
        .energy(treble_energy), .level(treble_level));

    atk_rel #(.ATTACK(ATTACK), .RELEASE(RELEASE)) atk_rel_bass (
        .clk(clk), .rst(rst), .level(bass_level), .valid(features_valid),
        .smooth(smooth_bass));
    atk_rel #(.ATTACK(ATTACK), .RELEASE(RELEASE)) atk_rel_mid (
        .clk(clk), .rst(rst), .level(mid_level), .valid(features_valid),
        .smooth(smooth_mid));
    atk_rel #(.ATTACK(ATTACK), .RELEASE(RELEASE)) atk_rel_treble (
        .clk(clk), .rst(rst), .level(treble_level), .valid(features_valid),
        .smooth(smooth_treble));

endmodule

`default_nettype wire
