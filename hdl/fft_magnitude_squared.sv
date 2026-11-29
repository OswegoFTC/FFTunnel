module fft_magnitude_squared (
    input wire clk,
    input wire rst,
    input wire signed [26:0] real_in,
    input wire signed [26:0] imag_in,
    input wire [9:0] bin_in,
    input wire fft_valid,
    input wire fft_last,
    input wire power_ready,

    output logic fft_ready,
    output logic [54:0] power_out,
    output logic [9:0] bin_out,
    output logic power_valid,
    output logic power_last
);

    logic signed [53:0] real_squared;
    logic signed [53:0] imag_squared;
    logic [9:0] bin;
    logic valid;
    logic last;
    logic advance;

    assign advance = !power_valid || power_ready;
    assign fft_ready = !rst && advance;

    always_ff @(posedge clk) begin
        if (rst) begin
            real_squared <= 0;
            imag_squared <= 0;
            bin <= 0;
            valid <= 0;
            last <= 0;
            power_out <= 0;
            bin_out <= 0;
            power_valid <= 0;
            power_last <= 0;
        end else if (advance) begin
            real_squared <= real_in * real_in;
            imag_squared <= imag_in * imag_in;
            bin <= bin_in;
            valid <= fft_valid;
            last <= fft_valid && fft_last;

            // add an extra bit to leave room in case the sum too large
            power_out <= {1'b0, real_squared} + {1'b0, imag_squared};
            bin_out <= bin;
            power_valid <= valid;
            power_last <= last;
        end
    end
endmodule
