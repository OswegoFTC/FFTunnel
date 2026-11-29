module audio_to_video_cdc (
    input wire clk,
    input wire rst,
    input wire clk_pixel,
    input wire rst_pixel,
    input wire [5:0] bar_index_in,
    input wire [7:0] bar_height_in,
    input wire bar_valid_in,

    output logic bar_ready,
    output logic [5:0] bar_index_out,
    output logic [7:0] bar_height_out,
    output logic bar_valid_out
);

    logic full;
    logic empty;
    logic wr_busy;
    logic rd_busy;
    logic wr_en;
    logic rd_en;
    logic [5:0] cdc_index;
    logic [7:0] cdc_height;
    logic cdc_valid;

    assign bar_ready = !rst && !wr_busy && !full;
    assign wr_en = bar_valid_in && bar_ready;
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
       .READ_DATA_WIDTH(14),          // DECIMAL
       .READ_MODE("std"),             // String
       .RELATED_CLOCKS(0),            // DECIMAL
       .SIM_ASSERT_CHK(0),            // DECIMAL; 0=disable simulation messages, 1=enable simulation messages
       .USE_ADV_FEATURES("1707"),     // String
       .WAKEUP_TIME(0),               // DECIMAL
       .WRITE_DATA_WIDTH(14),         // DECIMAL
       .WR_DATA_COUNT_WIDTH(8)        // DECIMAL
    )
    cdc_fifo (
        .wr_clk(clk),
        .rst(rst),
        .wr_rst_busy(wr_busy),
        .full(full),
        .din({bar_index_in, bar_height_in}),
        .wr_en(wr_en),
        .rd_clk(clk_pixel),
        .rd_rst_busy(rd_busy),
        .empty(empty),
        .dout({cdc_index, cdc_height}),
        .data_valid(cdc_valid),
        .rd_en(rd_en),
        .sleep(1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );

    always_ff @(posedge clk_pixel) begin

        if (rst_pixel || rd_busy) begin
            bar_index_out <= 0;
            bar_height_out <= 0;
            bar_valid_out <= 0;
        end

        else begin
            bar_valid_out <= cdc_valid;

            if (cdc_valid) begin
                bar_index_out <= cdc_index;
                bar_height_out <= cdc_height;
            end

        end
    end
endmodule
