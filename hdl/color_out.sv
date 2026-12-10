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
    input  wire circle_on,
    input  wire bright_dot,
    input  wire flash,
    input  wire  [7:0] brightness,
    input  wire  [7:0] tint_red,
    input  wire  [7:0] tint_green,
    input  wire        active_draw,
    output logic [7:0] red,
    output logic [7:0] green,
    output logic [7:0] blue
);

    logic [7:0] level;
    logic [7:0] ring_red;
    logic [7:0] ring_green;
    logic [7:0] ring_blue;
    logic [15:0] red_prod;
    logic [15:0] green_prod;
    assign level = flash ? 8'd255 : brightness;
    assign red_prod = tint_red * level;
    assign green_prod = tint_green * level;
    assign ring_red = red_prod[15:8];
    assign ring_green = green_prod[15:8];
    assign ring_blue = level;

    always_ff @(posedge clk) begin
        if (active_draw && (ring_on || bright_dot || (circle_on && flash))) begin
            red <= ring_red;
            green <= ring_green;
            blue <= ring_blue;
        end else if (active_draw && circle_on) begin
            red <= ring_red >> 1;
            green <= ring_green >> 1;
            blue <= ring_blue >> 1;
        end else begin
            red   <= 8'd0;
            green <= 8'd0;
            blue  <= 8'd0;
        end
    end

endmodule

`default_nettype wire
