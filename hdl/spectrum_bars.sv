module spectrum_bars #(
    parameter SHIFT = 38 // experiment with this value later
) (
    input wire clk,
    input wire rst,
    input wire [54:0] power_in,
    input wire [9:0] bin_in,
    input wire power_valid,
    input wire bar_ready,

    output logic power_ready,
    output logic [5:0] bar_index,
    output logic [7:0] bar_height,
    output logic bar_valid
);

    logic [54:0] scaled_power;
    logic advance;

    assign scaled_power = power_in >> SHIFT;
    assign advance = !bar_valid || bar_ready;
    assign power_ready = !rst && advance;

    always_ff @(posedge clk) begin

        if (rst) begin
            bar_index <= 0;
            bar_height <= 0;
            bar_valid <= 0;
        end 
        
        else if (advance) begin
            bar_valid <= 0;

            if (power_valid && bin_in >= 1 && bin_in <= 64) begin
                bar_index <= bin_in - 1'b1;
                bar_valid <= 1;
                
                if (scaled_power > 255) begin
                    bar_height <= 8'd255;
                end else begin
                    bar_height <= scaled_power[7:0];
                end

            end
        end
    end
endmodule
