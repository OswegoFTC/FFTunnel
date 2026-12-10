`timescale 1ns / 1ps
`default_nettype none

module top_level
    (
        input wire          clk_100mhz,
        output logic [15:0] led,
        // Pmod I2S2
        output logic        i2s_mclk,   // master clock to the ADC (from the FPGA)
        input wire          i2s_lrck,   // left/right clock (from the ADC)
        input wire          i2s_sclk,   // bit clock (from the ADC)
        input wire          i2s_sdata,  // serial audio data (from the ADC)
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

    // Audio Side (100 MHz, clk_100_passthrough)
    logic [1:0] rst_audio_sync;
    logic       sys_rst_audio;
    always_ff @(posedge clk_100_passthrough)
        rst_audio_sync <= {rst_audio_sync[0], btn[0]};
    assign sys_rst_audio = rst_audio_sync[1];

    // MCLK for the ADC: 100 MHz / 8 = 12.5 MHz.
    // LRCK = MCLK / 256, so the sample rate is ~48.8 kHz
    logic [2:0] mclk_div;
    always_ff @(posedge clk_100_passthrough)
        mclk_div <= mclk_div + 1'b1;
    assign i2s_mclk = mclk_div[2];

    //   i2s_rx -> sample_buffer -> window_apply -> fft_processor -> fft_magnitude_squared
    logic signed [15:0] data_out_i2s;
    logic               data_valid_i2s;

    i2s_rx i2s (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .sclk(i2s_sclk),
        .lrck(i2s_lrck),
        .sdin(i2s_sdata),
        .data_out(data_out_i2s),
        .data_valid(data_valid_i2s)
    );

    logic signed [15:0] data_out_sample;
    logic data_valid_sample;
    logic data_last_sample;
    logic sample_ready_window;

    sample_buffer sbuf (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .sample_in(data_out_i2s),
        .sample_valid(data_valid_i2s),
        .data_ready(sample_ready_window),
        .data_out(data_out_sample),
        .data_valid(data_valid_sample),
        .data_last(data_last_sample)
    );

    logic signed [15:0] tdata_window;
    logic tvalid_window;
    logic tlast_window;
    logic sample_ready_fft;

    window_apply window (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .sample_in(data_out_sample),
        .sample_valid(data_valid_sample),
        .sample_last(data_last_sample),
        .tready(sample_ready_fft),
        .sample_ready(sample_ready_window),
        .tdata(tdata_window),
        .tvalid(tvalid_window),
        .tlast(tlast_window)
    );

    logic signed [26:0] real_out_fft;
    logic signed [26:0] imag_out_fft;
    logic [9:0] bin_out_fft;
    logic fft_valid_fft;
    logic fft_last_fft;
    logic fft_ready_mag;

    fft_processor fft (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .sample_in(tdata_window),
        .sample_valid(tvalid_window),
        .sample_last(tlast_window),
        .fft_ready(fft_ready_mag),

        .sample_ready(sample_ready_fft),
        .real_out(real_out_fft),
        .imag_out(imag_out_fft),
        .bin_out(bin_out_fft),
        .fft_valid(fft_valid_fft),
        .fft_last(fft_last_fft)
    );

    logic [54:0] power_audio;
    logic [9:0] bin_audio;
    logic power_valid_audio;
    logic power_ready_audio;

    fft_magnitude_squared mag (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .real_in(real_out_fft),
        .imag_in(imag_out_fft),
        .bin_in(bin_out_fft),
        .fft_valid(fft_valid_fft),
        .fft_last(fft_last_fft),
        .power_ready(power_ready_audio),

        .fft_ready(fft_ready_mag),
        .power_out(power_audio),
        .bin_out(bin_audio),
        .power_valid(power_valid_audio),
        .power_last()
    );

    logic [7:0] bass_audio, mid_audio, treble_audio;
    logic features_valid_audio, features_ready_audio;

    multi_band_peak_extractor #(.SHIFT(29)) bands (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .power_in(power_audio), .bin_in(bin_audio), .power_valid(power_valid_audio),
        .features_ready(features_ready_audio),
        .power_ready(power_ready_audio),
        .bass(bass_audio), .mid(mid_audio), .treble(treble_audio),
        .features_valid(features_valid_audio)
    );

    // 100 MHz -> 74.25 MHz
    logic [7:0] bass_px, mid_px, treble_px;
    logic features_valid_px;

    audio_features_cdc features_cdc (
        .clk(clk_100_passthrough), .rst(sys_rst_audio),
        .clk_pixel(clk_pixel), .rst_pixel(sys_rst_pixel),
        .bass_in(bass_audio), .mid_in(mid_audio), .treble_in(treble_audio),
        .features_valid_in(features_valid_audio),
        .features_ready(features_ready_audio),
        .bass_out(bass_px), .mid_out(mid_px), .treble_out(treble_px),
        .features_valid_out(features_valid_px)
    );

    //  Video Side (74.25 MHz)
    logic [7:0] smooth_bass, smooth_mid, smooth_treble;

    feature_smoothing #(.SHIFT(0), .ATTACK(1), .RELEASE(3)) smoothing (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .bass_energy({4'b0, bass_px}),
        .mid_energy({4'b0, mid_px}),
        .treble_energy({4'b0, treble_px}),
        .features_valid(features_valid_px),
        .smooth_bass(smooth_bass), .smooth_mid(smooth_mid), .smooth_treble(smooth_treble)
    );

    localparam QUIET = 16;
    logic music_playing;
    logic [3:0] tunnel_speed;
    assign music_playing = (smooth_bass > QUIET) || (smooth_mid > QUIET) || (smooth_treble > QUIET);
    assign tunnel_speed  = music_playing ? 4'd1 : 4'd0;

    logic [5:0] tunnel_offset, tunnel_thickness;
    logic [7:0] tunnel_brightness;
    logic [7:0] tunnel_tint_red, tunnel_tint_green;

    animation_ctrl anim (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .new_frame(new_frame_hdmi),
        .speed(tunnel_speed),
        .smooth_bass(smooth_bass), .smooth_mid(smooth_mid), .smooth_treble(smooth_treble),
        .offset(tunnel_offset), .thickness(tunnel_thickness), .brightness(tunnel_brightness),
        .tint_red(tunnel_tint_red), .tint_green(tunnel_tint_green)
    );

    logic [7:0] tunnel_red, tunnel_green, tunnel_blue;
    logic tunnel_active_draw, tunnel_h_sync, tunnel_v_sync;

    tunnel_renderer tunnel(
        .new_frame(new_frame_hdmi),
        .bass(smooth_bass),
        .mid(smooth_mid),
        .treble(smooth_treble),
        .clk(clk_pixel),
        .rst(sys_rst_pixel),
        .h_count(h_count_hdmi),
        .v_count(v_count_hdmi),
        .active_draw(active_draw_hdmi),
        .h_sync(h_sync_hdmi),
        .v_sync(v_sync_hdmi),
        .offset(tunnel_offset),
        .thickness(tunnel_thickness),
        .brightness(tunnel_brightness),
        .tint_red(tunnel_tint_red),
        .tint_green(tunnel_tint_green),
        .red(tunnel_red),
        .green(tunnel_green),
        .blue(tunnel_blue),
        .out_active_draw(tunnel_active_draw),
        .out_h_sync(tunnel_h_sync),
        .out_v_sync(tunnel_v_sync));

    band_overlay #(.IN_DELAY(5)) meters (
        .clk(clk_pixel), .rst(sys_rst_pixel),
        .new_frame(new_frame_hdmi),
        .h_count(h_count_hdmi), .v_count(v_count_hdmi),
        .smooth_bass(smooth_bass), .smooth_mid(smooth_mid), .smooth_treble(smooth_treble),
        .raw_bass(bass_px), .raw_mid(mid_px), .raw_treble(treble_px),
        .tunnel_red(tunnel_red), .tunnel_green(tunnel_green), .tunnel_blue(tunnel_blue),
        .tunnel_active_draw(tunnel_active_draw), .tunnel_h_sync(tunnel_h_sync),
        .tunnel_v_sync(tunnel_v_sync),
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
        .video_data(blue), .control({v_sync_out, h_sync_out}),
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
