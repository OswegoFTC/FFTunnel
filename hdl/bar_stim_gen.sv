`timescale 1ns / 1ps
`default_nettype none

// fake data for the audio side
module bar_stim_gen #(
  parameter int FRAME_PERIOD = 1_584_000
) (
  input  wire        clk,
  input  wire        rst,
  output logic [5:0] bar_index,
  output logic [7:0] bar_height,
  output logic       bar_valid
);

  logic [20:0] count;     // counts up to FRAME_PERIOD
  logic        sending;
  logic [5:0]  idx;
  logic [7:0]  phase;

  // triangle wave
  logic [7:0] pos;
  assign pos = {idx[4:0], 3'b000} + phase;

  always_ff @(posedge clk) begin
    if (rst) begin
      count      <= '0;
      sending    <= 1'b0;
      idx        <= '0;
      phase      <= '0;
      bar_valid  <= 1'b0;
      bar_index  <= '0;
      bar_height <= '0;
    end else begin
      // start a burst every FRAME_PERIOD clocks
      if (count == FRAME_PERIOD - 1) begin
        count   <= '0;
        sending <= 1'b1;
        idx     <= '0;
        phase   <= phase + 8'd4;
      end else begin
        count <= count + 1'b1;
      end

      // send one bar per clock while sending
      bar_valid <= sending;
      if (sending) begin
        bar_index  <= idx;
        bar_height <= pos[7] ? {~pos[6:0], 1'b0} : {pos[6:0], 1'b0};
        if (idx == 6'd63) sending <= 1'b0;
        else              idx     <= idx + 1'b1;
      end
    end
  end

endmodule

`default_nettype wire
