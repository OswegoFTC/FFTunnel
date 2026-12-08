`timescale 1ns / 1ps
`default_nettype none

// test so the bar graph can show the three bands
// bars  2-19 = bass,  bars 23-40 = mid,  bars 44-61 = treble
module band_bars (
    input  wire        clk,
    input  wire        rst,
    input  wire  [7:0] bass,
    input  wire  [7:0] mid,
    input  wire  [7:0] treble,
    input  wire        features_valid,

    output logic [5:0] bar_index,
    output logic [7:0] bar_height,
    output logic       bar_valid
);

    logic [7:0] bass_q, mid_q, treble_q;
    logic       sending;
    logic [5:0] idx;

    always_ff @(posedge clk) begin
        if (rst) begin
            sending   <= 1'b0;
            idx       <= 6'd0;
            bar_valid <= 1'b0;
            bar_index <= 6'd0;
            bar_height <= 8'd0;
        end else begin
            bar_valid <= 1'b0;

            if (features_valid) begin
                bass_q   <= bass;
                mid_q    <= mid;
                treble_q <= treble;
                sending  <= 1'b1;
                idx      <= 6'd0;
            end else if (sending) begin
                bar_valid <= 1'b1;
                bar_index <= idx;
                if      (idx >= 2  && idx <= 19) bar_height <= bass_q;
                else if (idx >= 23 && idx <= 40) bar_height <= mid_q;
                else if (idx >= 44 && idx <= 61) bar_height <= treble_q;
                else                             bar_height <= 8'd0;

                if (idx == 6'd63) sending <= 1'b0;
                else              idx     <= idx + 1'b1;
            end
        end
    end

endmodule

`default_nettype wire
