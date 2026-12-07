`timescale 1ns / 1ps
`default_nettype none

// copies the 3 smoothed features on new_frame and holds
// them for the whole video frame so the picture cannot change mid frame
module frame_latch (
    input  wire        clk,
    input  wire        rst,
    input  wire        new_frame,
    input  wire  [7:0] bass,
    input  wire  [7:0] mid,
    input  wire  [7:0] treble,
    output logic [7:0] bass_q,
    output logic [7:0] mid_q,
    output logic [7:0] treble_q
);

    always_ff @(posedge clk) begin
        if (rst) begin
            bass_q   <= 8'd0;
            mid_q    <= 8'd0;
            treble_q <= 8'd0;
        end else if (new_frame) begin
            bass_q   <= bass;
            mid_q    <= mid;
            treble_q <= treble;
        end
    end

endmodule

`default_nettype wire
