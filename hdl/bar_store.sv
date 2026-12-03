`timescale 1ns / 1ps
`default_nettype none

// keeps the 64 bar heights.
// wr_bars updates whenever bar_valid is high.
module bar_store (
  input  wire        clk,
  input  wire        rst,
  input  wire  [5:0] bar_index,
  input  wire  [7:0] bar_height,
  input  wire        bar_valid,
  input  wire        frame_latch,   // connect to new_frame
  input  wire  [5:0] rd_index,
  output logic [7:0] rd_height
);

  logic [7:0] wr_bars   [64];
  logic [7:0] disp_bars [64];

  always_ff @(posedge clk) begin
    if (rst) begin
      for (int i = 0; i < 64; i++) begin
        wr_bars[i]   <= '0;
        disp_bars[i] <= '0;
      end
    end else begin
      if (bar_valid)   wr_bars[bar_index] <= bar_height;
      if (frame_latch)
        for (int i = 0; i < 64; i++) disp_bars[i] <= wr_bars[i];
    end
  end

  assign rd_height = disp_bars[rd_index];

endmodule

`default_nettype wire
