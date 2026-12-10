`timescale 1ns / 1ps
`default_nettype none

module circle_ray (
    input wire clk,
    input wire signed [11:0] dx,
    input wire signed [11:0] dy,
    input wire signed [11:0] cx, 
    input wire signed [11:0] cy,
    input wire [5:0] radius,
    output logic [4:0] dots
);

    logic signed [11:0] half_x, half_y;
    assign half_x = cx >>> 1;
    assign half_y = cy >>> 1;

    tunnel_dot front(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(cx),
        .cy(cy),
        .radius(radius),
        .inside_dot(dots[0]));
    tunnel_dot back(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(-cx),
        .cy(-cy),
        .radius(radius),
        .inside_dot(dots[1]));
    tunnel_dot near_front(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(half_x),
        .cy(half_y),
        .radius(radius),
        .inside_dot(dots[2]));
    tunnel_dot near_back(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(-half_x),
        .cy(-half_y),
        .radius(radius),
        .inside_dot(dots[3]));
    tunnel_dot far_front(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(cx + half_x),
        .cy(cy + half_y),
        .radius(radius),
        .inside_dot(dots[4]));
endmodule

`default_nettype wire
