`timescale 1ns / 1ps
`default_nettype none

module top_level
    (
        input wire          clk_100mhz,
        output logic [15:0] led,
        // camera bus
        input wire [7:0]    camera_d, // 8 parallel data wires
        input wire          cam_h_sync, // camera h_sync wire
        input wire          cam_v_sync, // camera v_sync wire
        input wire          cam_pclk, // camera pixel clock
        inout wire          i2c_scl, // i2c inout clock
        inout wire          i2c_sda, // i2c inout data
        input wire [15:0]   sw,
        input wire [3:0]    btn,
        output logic [2:0]  rgb0,
        output logic [2:0]  rgb1,
        // seven segment
        output logic [3:0]  ss0_an,//anode control for upper four digits of seven-seg display
        output logic [3:0]  ss1_an,//anode control for lower four digits of seven-seg display
        output logic [6:0]  ss0_c, //cathode controls for the segments of upper four digits
        output logic [6:0]  ss1_c, //cathod controls for the segments of lower four digits
        // hdmi port
        output logic [2:0]  hdmi_tx_p, //hdmi output signals (positives) (blue, green, red)
        output logic [2:0]  hdmi_tx_n, //hdmi output signals (negatives) (blue, green, red)
        output logic        hdmi_clk_p, hdmi_clk_n //differential hdmi clock
    );
    // Filename defining the commands we send to the camera on startup
    localparam CAMERA_SETTINGS_FILE = "rom.mem";
    // IF your camera feed comes out upside-down, download the alternate
    // memory file from the checkoff site, and replace "rom.mem" here
    // with "rom_vflip.mem".

    // shut up those RGBs
    assign rgb0     = 3'b0;
    assign rgb1     = 3'b0;
    assign ss0_an   = 4'hF;
    assign ss1_an   = 4'hF;
    assign ss0_c    = 7'h7F;
    assign ss1_c    = 7'h7F;

    // Clock and Reset Signals
    logic [1:0]    rst_sync;
    logic          sys_rst_camera;
    logic          sys_rst_pixel;

    logic clk_pixel;          // 74.25 MHz
    logic clk_5x;             // 371.25 MHz
    logic clk_hdmi_locked;

    logic          clk_100_passthrough;
    logic clk_camera, clk_camera_locked, clk_xc;

    // clocking wizards to generate the clock speeds we need for our different domains
    // clk_camera: 200MHz, fast enough to comfortably sample the cameera's PCLK (50MHz)
    cw_hdmi_clk_wiz wizard_hdmi(
        .sysclk(clk_100_passthrough),
        .clk_pixel(clk_pixel),
        .clk_tmds(clk_5x),
        .reset(0),
        .locked(clk_hdmi_locked)
    );

    cw_fast_clk_wiz wizard_migcam(
        .clk_in1(clk_100mhz),
        .clk_camera(clk_camera),
        .locked(clk_camera_locked),
        .clk_xc(clk_xc),
        .clk_100(clk_100_passthrough),
        .reset(0)
    );

    //assign sys_rst_camera = btn[0]; //use for resetting camera side of logic
    always_ff @(posedge clk_pixel) begin
        rst_sync <= {rst_sync[0], (btn[0] || !clk_hdmi_locked)};
    end
    assign sys_rst_pixel = rst_sync[1]; //use for resetting hdmi/draw side of logic


    // video signal generator signals
    logic           h_sync_hdmi;
    logic           v_sync_hdmi;
    logic [10:0]    h_count_hdmi;
    logic [9:0]     v_count_hdmi;
    logic           active_draw_hdmi;
    logic           new_frame_hdmi;
    logic [5:0]     frame_count_hdmi;

    // rgb output values
    logic [7:0]     red,green,blue;
    logic           active_draw_out, h_sync_out, v_sync_out;

    // assign red   = 8'hFF;
    // assign green = 8'h00;
    // assign blue  = 8'hFF;

    // HDMI video signal generator
    video_sig_gen vsg(
        .pixel_clk(clk_pixel),
        .rst(sys_rst_pixel),
        .h_count(h_count_hdmi),
        .v_count(v_count_hdmi),
        .v_sync(v_sync_hdmi),
        .h_sync(h_sync_hdmi),
        .new_frame(new_frame_hdmi),
        .active_draw(active_draw_hdmi),
        .frame_count(frame_count_hdmi)
    );

    logic [5:0] bar_index;
    logic [7:0] bar_height;
    logic       bar_valid;

    bar_stim_gen stim (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .bar_index(bar_index), .bar_height(bar_height), .bar_valid(bar_valid)
    );

    logic [5:0] bar_rd_index;
    logic [7:0] bar_rd_height;
    bar_store store (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .bar_index(bar_index), .bar_height(bar_height), .bar_valid(bar_valid),
        .frame_latch(new_frame_hdmi),
        .rd_index(bar_rd_index), .rd_height(bar_rd_height)
    );

    bar_graph_renderer render (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .h_count(h_count_hdmi), .v_count(v_count_hdmi),
        .active_draw(active_draw_hdmi), .h_sync(h_sync_hdmi), .v_sync(v_sync_hdmi),
        .bar_rd_index(bar_rd_index), .bar_rd_height(bar_rd_height),
        .red(red), .green(green), .blue(blue),
        .out_active_draw(active_draw_out), .out_h_sync(h_sync_out), .out_v_sync(v_sync_out)
    );


    // HDMI Output: just like before!

    logic [9:0] tmds_10b [0:2]; //output of each TMDS encoder!
    logic       tmds_signal [2:0]; //output of each TMDS serializer!

    //three tmds_encoders (blue, green, red)
    //note green should have no control signal like red
    //the blue channel DOES carry the two sync signals:
    //  * control[0] = horizontal sync signal
    //  * control[1] = vertical sync signal

    tmds_encoder tmds_red (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .video_data(red), .control(2'b0),
        .video_enable(active_draw_out),
        .tmds(tmds_10b[2])
    );
    tmds_encoder tmds_green (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .video_data(green), .control(2'b0),
        .video_enable(active_draw_out),
        .tmds(tmds_10b[1])
    );
    tmds_encoder tmds_blue (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .video_data(blue), .control({v_sync_hdmi, h_sync_hdmi}),
        .video_enable(active_draw_out),
        .tmds(tmds_10b[0])
    );


    //three tmds_serializers (blue, green, red):
    //MISSING: two more serializers for the green and blue tmds signals.
    tmds_serializer red_ser(
        .clk_pixel(clk_pixel), .clk_5x(clk_5x), .rst(sys_rst_pixel),
        .tmds_in(tmds_10b[2]), .tmds_out(tmds_signal[2])
    );
    tmds_serializer green_ser(
        .clk_pixel(clk_pixel), .clk_5x(clk_5x), .rst(sys_rst_pixel),
        .tmds_in(tmds_10b[1]), .tmds_out(tmds_signal[1])
    );
    tmds_serializer blue_ser(
        .clk_pixel(clk_pixel), .clk_5x(clk_5x), .rst(sys_rst_pixel),
        .tmds_in(tmds_10b[0]), .tmds_out(tmds_signal[0])
    );

    //output buffers generating differential signals:
    //three for the r,g,b signals and one that is at the pixel clock rate
    //the HDMI receivers use recover logic coupled with the control signals asserted
    //during blanking and sync periods to synchronize their faster bit clocks off
    //of the slower pixel clock (so they can recover a clock of about 742.5 MHz from
    //the slower 74.25 MHz clock)
    OBUFDS OBUFDS_blue (.I(tmds_signal[0]), .O(hdmi_tx_p[0]), .OB(hdmi_tx_n[0]));
    OBUFDS OBUFDS_green(.I(tmds_signal[1]), .O(hdmi_tx_p[1]), .OB(hdmi_tx_n[1]));
    OBUFDS OBUFDS_red  (.I(tmds_signal[2]), .O(hdmi_tx_p[2]), .OB(hdmi_tx_n[2]));
    OBUFDS OBUFDS_clock(.I(clk_pixel), .O(hdmi_clk_p), .OB(hdmi_clk_n));

    // a handful of debug signals for writing to registers

    assign led[0]    = clk_hdmi_locked;
    assign led[1]    = sys_rst_pixel;
    assign led[15:2] = '0;
endmodule // top_level


`default_nettype wire
