module fft_processor (
    input wire clk,
    input wire rst,
    input wire signed [15:0] sample_in,
    input wire sample_valid,
    input wire sample_last,
    input wire fft_ready,

    output logic sample_ready,
    output logic signed [26:0] real_out,
    output logic signed [26:0] imag_out,
    output logic [9:0] bin_out,
    output logic fft_valid,
    output logic fft_last
);

    logic configured;
    logic config_ready;
    logic [2:0] config_wait;
    logic running;
    logic input_ready;
    assign running = configured && config_wait == 4 && !rst;
    assign sample_ready = running && input_ready;

    logic [63:0] data_out;
    logic [15:0] user_out;
    logic valid_out, last_out;

    assign real_out = data_out[26:0];
    assign imag_out = data_out[58:32];
    assign bin_out = user_out[9:0];

    assign fft_valid = running && valid_out;
    assign fft_last = running && last_out;

    always_ff @(posedge clk) begin

        if (rst) begin
            configured <= 0;
            config_wait <= 0;
        end

        else if (!configured) begin
            if (config_ready) begin
                configured <= 1;
            end
        end

        else if (config_wait < 4) begin
            config_wait <= config_wait + 1;
        end
    end

    // hold rst high for at least two clocks
    xfft_0 fft (
        .aclk(clk),
        .aresetn(!rst),
        .s_axis_config_tdata(8'd1),
        .s_axis_config_tvalid(!configured && !rst),
        .s_axis_config_tready(config_ready),
        .s_axis_data_tdata({16'd0, sample_in}),
        .s_axis_data_tvalid(sample_valid && running),
        .s_axis_data_tready(input_ready),
        .s_axis_data_tlast(sample_last),
        .m_axis_data_tdata(data_out),
        .m_axis_data_tuser(user_out),
        .m_axis_data_tvalid(valid_out),
        .m_axis_data_tready(fft_ready && running),
        .m_axis_data_tlast(last_out),
        .event_frame_started(),
        .event_tlast_unexpected(),
        .event_tlast_missing(),
        .event_status_channel_halt(),
        .event_data_in_channel_halt(),
        .event_data_out_channel_halt()
    );
endmodule
