`timescale 1ns / 1ps

module audio_features_cdc (
    input wire clk,
    input wire rst,
    input wire clk_pixel,
    input wire rst_pixel,
    input wire [7:0] bass_in,
    input wire [7:0] mid_in,
    input wire [7:0] treble_in,
    input wire features_valid_in,

    output logic features_ready,
    output logic [7:0] bass_out,
    output logic [7:0] mid_out,
    output logic [7:0] treble_out,
    output logic features_valid_out
);

    logic full;
    logic empty;
    logic wr_busy;
    logic rd_busy;
    logic wr_en;
    logic rd_en;
    logic [7:0] cdc_bass;
    logic [7:0] cdc_mid;
    logic [7:0] cdc_treble;
    logic cdc_valid;

    assign features_ready = !rst && !wr_busy && !full;
    assign wr_en = features_valid_in && features_ready;
    assign rd_en = !rst_pixel && !rd_busy && !empty;

    xpm_fifo_async #(
       .CASCADE_HEIGHT(0),            // DECIMAL
       .CDC_SYNC_STAGES(2),           // DECIMAL
       .DOUT_RESET_VALUE("0"),        // String
       .ECC_MODE("no_ecc"),           // String
       .EN_SIM_ASSERT_ERR("warning"), // String
       .FIFO_MEMORY_TYPE("auto"),     // String
       .FIFO_READ_LATENCY(1),         // DECIMAL
       .FIFO_WRITE_DEPTH(128),       // DECIMAL
       .FULL_RESET_VALUE(0),          // DECIMAL
       .PROG_EMPTY_THRESH(10),        // DECIMAL
       .PROG_FULL_THRESH(10),         // DECIMAL
       .RD_DATA_COUNT_WIDTH(8),       // DECIMAL
       .READ_DATA_WIDTH(24),          // DECIMAL
       .READ_MODE("std"),             // String
       .RELATED_CLOCKS(0),            // DECIMAL
       .SIM_ASSERT_CHK(0),            // DECIMAL; 0=disable simulation messages, 1=enable simulation messages
       .USE_ADV_FEATURES("1707"),     // String
       .WAKEUP_TIME(0),               // DECIMAL
       .WRITE_DATA_WIDTH(24),         // DECIMAL
       .WR_DATA_COUNT_WIDTH(8)        // DECIMAL
    )
    cdc_fifo (
        .wr_clk(clk),
        .rst(rst),
        .wr_rst_busy(wr_busy),
        .full(full),
        .din({treble_in, mid_in, bass_in}),
        .wr_en(wr_en),
        .rd_clk(clk_pixel),
        .rd_rst_busy(rd_busy),
        .empty(empty),
        .dout({cdc_treble, cdc_mid, cdc_bass}),
        .data_valid(cdc_valid),
        .rd_en(rd_en),
        .sleep(1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );

    always_ff @(posedge clk_pixel) begin

        if (rst_pixel || rd_busy) begin
            bass_out <= 0;
            mid_out <= 0;
            treble_out <= 0;
            features_valid_out <= 0;
        end

        else begin
            features_valid_out <= cdc_valid;

            if (cdc_valid) begin
                bass_out <= cdc_bass;
                mid_out <= cdc_mid;
                treble_out <= cdc_treble;
            end

        end
    end
endmodule
