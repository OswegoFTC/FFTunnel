`timescale 1ns / 1ps
`default_nettype none

module tunnel_dot (
    input wire clk,
    input wire signed [11:0] dx,
    input wire signed [11:0] dy,
    input wire signed [11:0] cx,
    input wire signed [11:0] cy,
    input wire [5:0] radius,
    output logic inside_dot
);
    logic signed [12:0] x, y;
    logic [12:0] ax, ay;
    always_ff @(posedge clk) begin
        x <= dx - cx;
        y <= dy - cy;
    end
    assign ax = x[12] ? -x : x;
    assign ay = y[12] ? -y : y;

    // trim the corners of the square to round the dot
    always_ff @(posedge clk) begin
        inside_dot <= ax <= radius && ay <= radius &&
                      ax + ay <= radius + (radius >> 1);
    end
endmodule

`default_nettype wire
