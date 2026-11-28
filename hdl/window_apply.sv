module window_apply #(
    parameter COEFF_FILE = "data/hann_1024_q15.mem"
) (
    input wire clk,
    input wire rst,

    input wire signed [15:0] sample_in,
    input wire sample_valid,
    input wire sample_last,
    input wire tready


    output logic sample_ready,
    output logic signed [15:0] tdata,
    output logic tvalid,
    output logic tlast,
);

    logic [9:0] sample_index;
    logic signed [15:0] window_coeff;
    logic signed [15:0] sample_read;
    logic signed [15:0] sample_reg;
    logic signed [31:0] product;
    
    logic valid_read;
    logic valid_reg;
    logic valid_product;
    logic last_read;
    logic last_reg;
    logic last_product;
    logic advance;

    assign advance = !tvalid || tready;
    assign sample_ready = !rst && advance;

    // keep both rom stages still when the output is stuck
    xilinx_single_port_ram_read_first #(
        .RAM_WIDTH(16),
        .RAM_DEPTH(1024),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(COEFF_FILE)
    ) window_rom (
        .addra(sample_index),
        .dina(16'b0),
        .clka(clk),
        .wea(1'b0),
        .ena(sample_ready),
        .rsta(rst),
        .regcea(sample_ready),
        .douta(window_coeff)
    );

    always_ff @(posedge clk) begin
        if (rst) begin
            sample_index <= 0;
            sample_read <= 0;
            sample_reg <= 0;
            product <= 0;
            tdata <= 0;
            valid_read <= 0;
            valid_reg <= 0;
            valid_product <= 0;
            tvalid <= 0;
            last_read <= 0;
            last_reg <= 0;
            last_product <= 0;
            tlast <= 0;
        end else if (advance) begin
            sample_read <= sample_in;
            valid_read <= sample_valid;
            last_read <= sample_valid && sample_last;

            sample_reg <= sample_read;
            valid_reg <= valid_read;
            last_reg <= last_read;

            product <= sample_reg * window_coeff;
            valid_product <= valid_reg;
            last_product <= last_reg;

            tdata <= product >>> 15;
            tvalid <= valid_product;
            tlast <= last_product;

            if (sample_valid && sample_ready) begin
                if (sample_last) begin
                    sample_index <= 0;
                end else begin
                    sample_index <= sample_index + 1'b1;
                end
            end
        end
    end

endmodule
