`timescale 1ns / 1ps
`default_nettype none

// draws 3 band meters in bottom-left

// bass: red
// mid: green
// treble: blue
// height = smoothed value

// after tunnel_renderer and before TMDS
module band_overlay #(
    parameter IN_DELAY = 5
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        new_frame,
    input  wire [10:0] h_count,
    input  wire [9:0]  v_count,

    // smoothed bar height and raw displayed as white tick
    input  wire [7:0]  smooth_bass,
    input  wire [7:0]  smooth_mid,
    input  wire [7:0]  smooth_treble,
    input  wire [7:0]  raw_bass,
    input  wire [7:0]  raw_mid,
    input  wire [7:0]  raw_treble,

    // from tunnel_renderer
    input  wire [7:0]  tunnel_red,
    input  wire [7:0]  tunnel_green,
    input  wire [7:0]  tunnel_blue,
    input  wire        tunnel_active_draw,
    input  wire        tunnel_h_sync,
    input  wire        tunnel_v_sync,

    // to the TMDS
    output logic [7:0] red,
    output logic [7:0] green,
    output logic [7:0] blue,
    output logic       out_active_draw,
    output logic       out_h_sync,
    output logic       out_v_sync
);

    localparam BASE_Y = 692; // bottom of the bars

    // holds values steady
    logic [7:0] bass_s, mid_s, treble_s, bass_r, mid_r, treble_r;
    always_ff @(posedge clk) begin
        if (rst) begin
            bass_s <= 0; mid_s <= 0; treble_s <= 0;
            bass_r <= 0; mid_r <= 0; treble_r <= 0;
        end else if (new_frame) begin
            bass_s <= smooth_bass;  mid_s <= smooth_mid;  treble_s <= smooth_treble;
            bass_r <= raw_bass;     mid_r <= raw_mid;     treble_r <= raw_treble;
        end
    end

    logic [10:0] h_pipe [IN_DELAY];
    logic [9:0]  v_pipe [IN_DELAY];
    always_ff @(posedge clk) begin
        h_pipe[0] <= h_count;
        v_pipe[0] <= v_count;
        for (int i = 1; i < IN_DELAY; i++) begin
            h_pipe[i] <= h_pipe[i-1];
            v_pipe[i] <= v_pipe[i-1];
        end
    end

    logic [10:0] h;
    logic [9:0]  v;
    assign h = h_pipe[IN_DELAY-1];
    assign v = v_pipe[IN_DELAY-1];

    logic in_panel, in_bass, in_mid, in_treble;
    assign in_panel  = (h >= 16)  && (h <= 135) && (v >= 424) && (v <= 703);
    assign in_bass   = (h >= 28)  && (h <= 51);
    assign in_mid    = (h >= 64)  && (h <= 87);
    assign in_treble = (h >= 100) && (h <= 123);

    // value for the column this pixel is in
    logic [7:0] col_smooth, col_raw;
    always_comb begin
        if (in_bass)        begin col_smooth = bass_s;   col_raw = bass_r;   end
        else if (in_mid)    begin col_smooth = mid_s;    col_raw = mid_r;    end
        else                begin col_smooth = treble_s; col_raw = treble_r; end
    end

    logic in_column, on_bar, on_tick;
    assign in_column = in_bass || in_mid || in_treble;
    assign on_bar    = in_column && (v < BASE_Y) && (v >= BASE_Y - col_smooth);
    assign on_tick   = in_column && ((v == BASE_Y - 1 - col_raw) || (v == BASE_Y - col_raw));

    // choose color
    always_ff @(posedge clk) begin
        if (!tunnel_active_draw) begin
            {red, green, blue} <= 24'h000000;
        end else if (in_panel && on_tick) begin
            {red, green, blue} <= 24'hFFFFFF;
        end else if (in_panel && on_bar) begin
            if (in_bass)      {red, green, blue} <= 24'hFF3030; // bass
            else if (in_mid)  {red, green, blue} <= 24'h30E030; // mid
            else              {red, green, blue} <= 24'h3070FF; // treble
        end else if (in_panel) begin
            {red, green, blue} <= 24'h181818; // panel background
        end else begin
            {red, green, blue} <= {tunnel_red, tunnel_green, tunnel_blue};
        end

        out_active_draw <= tunnel_active_draw;
        out_h_sync      <= tunnel_h_sync;
        out_v_sync      <= tunnel_v_sync;
    end

endmodule

`default_nettype wire
