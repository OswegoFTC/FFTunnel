`timescale 1ns / 1ps
`default_nettype none

// 64 green bars across the 1280px wide screen.
// Each bar is 20 px: 16px bar, 4px gap.
module bar_graph_renderer #(
  parameter int BASE_Y = 660
) (
  input  wire         clk,
  input  wire         rst,
  input  wire  [10:0] h_count,
  input  wire  [9:0]  v_count,
  input  wire         active_draw,
  input  wire         h_sync,
  input  wire         v_sync,

  output logic [5:0]  bar_rd_index,   // to bar_store
  input  wire  [7:0]  bar_rd_height,  // from bar_store

  output logic [7:0]  red,
  output logic [7:0]  green,
  output logic [7:0]  blue,
  output logic        out_active_draw,
  output logic        out_h_sync,
  output logic        out_v_sync
);

  logic [22:0] prod;
  assign prod = h_count * 12'd3277;

  logic [5:0]  bar1;
  logic [4:0]  xin1;    // 0..19 position inside the bar slot
  logic [9:0]  v1;
  logic        ad1, hs1, vs1;
  always_ff @(posedge clk) begin
    bar1 <= prod[21:16];
    xin1 <= h_count - prod[22:16] * 11'd20;
    v1   <= v_count;
    ad1  <= active_draw;
    hs1  <= h_sync;
    vs1  <= v_sync;
  end

  assign bar_rd_index = bar1;

  logic in_bar;
  assign in_bar = (xin1 < 5'd16)                          // not in the gap
               && (v1 < BASE_Y)                           // above the baseline
               && (v1 >= BASE_Y - {bar_rd_height, 1'b0}); // below the bar's top

  always_ff @(posedge clk) begin
    if (rst || !ad1)   {red, green, blue} <= 24'h000000;
    else if (in_bar)   {red, green, blue} <= 24'h00E040;  // green bar
    else               {red, green, blue} <= 24'h000000;  // black background
    out_active_draw <= ad1;
    out_h_sync      <= hs1;
    out_v_sync      <= vs1;
  end

endmodule

`default_nettype wire
