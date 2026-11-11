
module i2s_rx (
    input wire clk, // 100 MHz system clock
    input wire rst,

    input wire sclk, // I2S bit clock
    input wire lrck, // left/right channel select
    input wire sdin, // audio input

    output logic signed [15:0] data_out,
    output logic data_valid
);

    // synchronizing everything
    logic sclk_meta;
    logic sclk_sync;
    logic sclk_prev;
    logic sclk_rising;

    assign sclk_rising = sclk_sync && !sclk_prev;

    logic lrck_meta;
    logic lrck_sync;
    logic lrck_prev;
    logic lrck_changed;

    assign lrck_changed = lrck_sync != lrck_prev;

    logic sdin_meta;
    logic sdin_sync;
    
    always_ff @(posedge clk) begin
        if (rst) begin
            sclk_meta <= 0;
            sclk_sync <= 0;
            sclk_prev <= 0;

            lrck_meta <= 0;
            lrck_sync <= 0;
            lrck_prev <= 0;

            sdin_meta <= 0;
            sdin_sync <= 0;

        end else begin
            sclk_meta <= sclk;
            sclk_sync <= sclk_meta;
            sclk_prev <= sclk_sync;

            lrck_meta <= lrck;
            lrck_sync <= lrck_meta;
            lrck_prev <= lrck_sync;

            sdin_meta <= sdin;
            sdin_sync <= sdin_meta;
        end
    end

    logic [4:0] bit_count;

    always_ff @(posedge clk) begin
        if (rst) begin
            bit_count <= 0;
        end else if (lrck_changed) begin
            bit_count <= 0;
        end else if (sclk_rising) begin
            bit_count <= bit_count + 1'b1;
        end
    end

    logic [23:0] data_received;

    always_ff @(posedge clk) begin
        if (rst) begin 
            data_received <= 0;
            data_out <= 0;
            data_valid <= 0;
        end else begin
            data_valid <= 0;

            if (sclk_rising && lrck_sync == 0) begin
                if (bit_count > 0 && bit_count < 25) begin
                    data_received <= {data_received[22:0], sdin_sync};
                end 
                
                if (bit_count == 24) begin
                    data_out <= data_received[22:7];
                    data_valid <= 1;
                end
                
            end

        end
    end

endmodule
