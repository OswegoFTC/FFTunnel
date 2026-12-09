`timescale 1ns / 1ps
`default_nettype none

// ring color scaled by brightness
// black elsewhere
//   red = 3/4 * brightness
//   green = 3/8 * brightness
//   blue = brightness
module color_out (
    input  wire        clk,
    input  wire        ring_on,
    input  wire  [7:0] brightness,
    input  wire        active_draw,
    output logic [7:0] red,
    output logic [7:0] green,
    output logic [7:0] blue
);

    always_ff @(posedge clk) begin
        if (active_draw && ring_on) begin
            red   <= (brightness >> 1) + (brightness >> 2);
            green <= (brightness >> 2) + (brightness >> 3);
            blue  <= brightness;
        end else begin
            red   <= 8'd0;
            green <= 8'd0;
            blue  <= 8'd0;
        end
    end

endmodule

`default_nettype wire
