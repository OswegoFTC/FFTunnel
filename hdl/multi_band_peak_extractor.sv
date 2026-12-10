`timescale 1ns / 1ps

module multi_band_peak_extractor #(
    parameter SHIFT = 38
) (
    input wire clk,
    input wire rst,
    input wire [54:0] power_in,
    input wire [9:0] bin_in,
    input wire power_valid,
    input wire features_ready,

    output logic power_ready,
    output logic [7:0] bass,
    output logic [7:0] mid,
    output logic [7:0] treble,
    output logic features_valid
);

    logic [54:0] scaled_power;
    logic advance;

    assign scaled_power = power_in >> SHIFT;
    assign advance = !features_valid || features_ready;
    assign power_ready = !rst && advance;

    logic [7:0] height;

    always_comb begin

        if (scaled_power > 255) begin
            height = 8'd255;
        end else begin
            height = scaled_power[7:0];
        end
    end

    logic [7:0] bass_peak, mid_peak;
    logic [7:0] treble_peak;

    always_ff @(posedge clk) begin

        if (rst) begin
            bass_peak <= 0;
            mid_peak <= 0;
            treble_peak <= 0;
            bass <= 0;
            mid <= 0;
            treble <= 0;
            features_valid <= 0;
        end

        else if (advance) begin
            features_valid <= 0;

            if (power_valid) begin
                if (bin_in == 0) begin
                    bass_peak <= 0;
                    mid_peak <= 0;
                    treble_peak <= 0;
                end

                else if (bin_in <= 5) begin
                    if (height > bass_peak) begin
                        bass_peak <= height;
                    end
                end
                else if (bin_in <= 32) begin
                    if (height > mid_peak) begin
                        mid_peak <= height;
                    end
                end
                else if (bin_in < 512) begin
                    if (height > treble_peak) begin
                        treble_peak <= height;
                    end
                end

                else if (bin_in == 512) begin
                    bass <= bass_peak;
                    mid <= mid_peak;

                    // include bin 512 too
                    if (height > treble_peak) begin
                        treble <= height;
                    end else begin
                        treble <= treble_peak;
                    end

                    features_valid <= 1;

                    bass_peak <= 0;
                    mid_peak <= 0;
                    treble_peak <= 0;
                end
            end
        end
    end
endmodule
