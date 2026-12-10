`timescale 1ns / 1ps
`default_nettype none

// 74.25 MHz

// rings move outward, one pixel per clock, no frame buffer
// coord_gen -> abs_max -> ring_pos -> ring_cmp -> color_out
// one register per stage so pixels color delayed by 5
// h_count, v_count go in and active_draw, h_sync, v_sync are delayed to match
//
// offset, thickness, brightness only change once per frame so they dont need delay
module tunnel_renderer (
    input  wire        clk,
    input  wire        rst,
    input  wire [10:0] h_count,
    input  wire [9:0]  v_count,
    input  wire        active_draw,
    input  wire        h_sync,
    input  wire        v_sync,

    input wire new_frame,
    input wire [7:0] bass,
    input wire [7:0] mid,
    input wire [7:0] treble,

    input  wire [5:0]  offset,
    input  wire [5:0]  thickness,
    input  wire [7:0]  brightness,

    output logic [7:0] red,
    output logic [7:0] green,
    output logic [7:0] blue,
    output logic       out_active_draw,
    output logic       out_h_sync,
    output logic       out_v_sync
);

    logic signed [11:0] dx, dy;
    logic        [10:0] r;
    logic        [5:0]  q;
    logic               ring_on;


    logic [5:0] cooldown;
    logic armed;
    logic loud_armed;
    logic slot;
    logic [1:0] pattern;
    logic [1:0] impact;
    logic launch;
    assign launch = cooldown == 0 && bass >= 32;


    always_ff @(posedge clk) begin
        if (rst) begin
            cooldown <= 0;
            loud_armed <= 1;
            slot <= 0;
            pattern <= 0;
            impact <= 0;
        end else if (new_frame) begin
            if (bass < 40) begin
                loud_armed <= 1;
            end
            if (cooldown != 0) begin
                cooldown <= cooldown - 1'b1;
            end
            if (launch) begin
                // leave each group time to move out before reusing it
                if (bass >= 160) begin
                    cooldown <= 23;
                end else begin
                    cooldown <= 47;
                end
                slot <= !slot;
                pattern <= pattern + 1'b1;
            end
            if (loud_armed && bass >= 192) begin
                loud_armed <= 0;
                impact <= 2;
            end else if (impact != 0) begin
                impact <= impact - 1'b1;
            end
        end
    end

    logic dot_a, dot_b, bright_a, bright_b;
    circle_group group_a(
        .clk(clk),
        .rst(rst),
        .new_frame(new_frame),
        .launch(launch && !slot),
        .pattern_in(pattern),
        .mirror_in(treble > mid),
        .bass(bass),
        .dx(dx),
        .dy(dy),
        .circle_on(dot_a),
        .bright(bright_a));
    circle_group group_b(
        .clk(clk),
        .rst(rst),
        .new_frame(new_frame),
        .launch(launch && slot),
        .pattern_in(pattern),
        .mirror_in(treble > mid),
        .bass(bass),
        .dx(dx),
        .dy(dy),
        .circle_on(dot_b),
        .bright(bright_b));

    coord_gen cg(
        .clk(clk),
        .h_count(h_count),
        .v_count(v_count),
        .impact(impact),
        .dx(dx),
        .dy(dy));
    abs_max am(
        .clk(clk),
        .dx(dx),
        .dy(dy),
        .r(r));
    ring_pos rp(
        .clk(clk),
        .r(r),
        .offset(offset),
        .q(q));
    ring_cmp rc(
        .clk(clk),
        .q(q),
        .thickness(thickness),
        .ring_on(ring_on));

    logic [3:0] ad_pipe;
    always_ff @(posedge clk) begin
        ad_pipe <= {ad_pipe[2:0], active_draw};
    end

    color_out co(
        .clk(clk),
        .circle_on(dot_a || dot_b),
        .bright_dot(bright_a || bright_b),
        .flash(impact == 2),
        .ring_on(ring_on),
        .brightness(brightness),
        .active_draw(ad_pipe[3] && !rst),
        .red(red),
        .green(green),
        .blue(blue));

    logic [4:0] hs_pipe, vs_pipe, ad_out_pipe;
    always_ff @(posedge clk) begin
        hs_pipe     <= {hs_pipe[3:0], h_sync};
        vs_pipe     <= {vs_pipe[3:0], v_sync};
        ad_out_pipe <= {ad_out_pipe[3:0], active_draw};
    end
    assign out_h_sync      = hs_pipe[4];
    assign out_v_sync      = vs_pipe[4];
    assign out_active_draw = ad_out_pipe[4];

endmodule

`default_nettype wire
