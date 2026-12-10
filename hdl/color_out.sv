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
    input  wire        active_draw,
    output logic [7:0] red,
    output logic [7:0] green,
    output logic [7:0] blue
);

    logic [7:0] level;
    logic [7:0] ring_red;
    logic [7:0] ring_green;
    logic [7:0] ring_blue;
    assign level = flash ? 8'd255 : brightness;
    assign ring_red = (level >> 1) + (level >> 2);
    assign ring_green = (level >> 2) + (level >> 3);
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
