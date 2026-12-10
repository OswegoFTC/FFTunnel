`timescale 1ns / 1ps
`default_nettype none

module circle_group (
    input wire clk,
    input wire rst,
    input wire new_frame,
    input wire launch,
    input wire [1:0] pattern_in,
    input wire mirror_in,
    input wire [7:0] bass,
    input wire signed [11:0] dx,
    input wire signed [11:0] dy,
    output logic circle_on,
    output logic bright
);
    logic [5:0] age;
    logic signed [11:0] travel;
    logic [1:0] pattern;
    logic mirror;
    logic active;
    logic [19:0] enabled;
    integer n;

    always_ff @(posedge clk) begin
        if (rst) begin
            enabled <= 0;
            age <= 0;
            travel <= 0;
            active <= 0;
            pattern <= 0;
            mirror <= 0;
        end else if (new_frame) begin
            if (launch) begin
                age <= 0;
                travel <= 12;
                // each extra 11 bass units adds one dot to this group
                for (n = 0; n < 20; n = n + 1) begin
                    enabled[n] <= bass >= 32 + 11*n;
                end
                pattern <= pattern_in;
                mirror <= mirror_in;
                active <= 1;
            end else if (active) begin
                if (age == 47) begin
                    active <= 0;
                end else begin
                    age <= age + 1'b1;
                    travel <= travel + 4 + (age >> 1);
                end
            end
        end
    end

    logic signed [11:0] x0;
    logic signed [11:0] y0;
    logic signed [11:0] x1;
    logic signed [11:0] y1;
    logic signed [11:0] x2;
    logic signed [11:0] y2;
    always_comb begin
        x0 = travel;
        y0 = travel >>> 1;
        x1 = travel >>> 1;
        y1 = -travel;
        x2 = -(travel >>> 1);
        y2 = travel >>> 2;

        case (pattern)

            2'd1: begin
                y0 = -travel;
                y1 = -(travel >>> 2);
            end

            2'd2: begin
                x1 = -travel;
                y2 = -(travel >>> 1);
            end

            2'd3: begin
                x0 = travel >>> 2;
                y0 = travel;
                x2 = -travel;
            end

            default: begin
                // use the starting positions above
            end
        endcase

        if (mirror) begin
            x0 = -x0;
            x1 = -x1;
            x2 = -x2;
        end
    end

    logic [5:0] size;
    assign size = 3 + (age >> 1);
    logic [19:0] dots;
    logic hit;
    circle_ray ray0(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(x0),
        .cy(y0),
        .radius(size),
        .dots({
            dots[16],
            dots[12],
            dots[8],
            dots[4],
            dots[0]
        }));

    circle_ray ray1(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(x1),
        .cy(y1),
        .radius(size),
        .dots({
            dots[17],
            dots[13],
            dots[9],
            dots[5],
            dots[1]
        }));

    circle_ray ray2(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(x2),
        .cy(y2),
        .radius(size >> 1),
        .dots({
            dots[18],
            dots[14],
            dots[10],
            dots[6],
            dots[2]
        }));

    circle_ray ray3(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .cx(-x0),
        .cy(y0),
        .radius(size),
        .dots({
            dots[19],
            dots[15],
            dots[11],
            dots[7],
            dots[3]
        }));

    assign hit = |(dots & enabled);

    // both outputs line up with ring_cmp
    always_ff @(posedge clk) begin
        circle_on <= active && hit;
        bright <= active && age < 3 && hit;
    end
endmodule

`default_nettype wire
