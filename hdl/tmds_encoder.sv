`timescale 1ns / 1ps
`default_nettype none

module tmds_encoder(
        input wire clk,
        input wire rst,
        input wire [7:0] video_data,  // video data (red, green or blue)
        input wire [1:0] control, //for blue set to {vs,hs}, else will be 0
        input wire video_enable,  // video data enable, to choose between control or video signal
        output logic [9:0] tmds
    );
    logic [8:0] q_m;
    //you can assume a functioning (version of tm_choice for you.)
    tm_choice mtm(
        .d(video_data),
        .q_m(q_m));

    logic signed [4:0] cnt;

    // N1 = ones in q_m[7:0]; diff = N1 - N0 = 2*N1 - 8
    wire [3:0] n1 = q_m[0] + q_m[1] + q_m[2] + q_m[3]
                  + q_m[4] + q_m[5] + q_m[6] + q_m[7];
    wire signed [4:0] n1_s = {1'b0, n1};
    wire signed [4:0] diff = (n1_s <<< 1) - 5'sd8;   // N1 - N0, range -8..8

    wire signed [4:0] q8_x2 = q_m[8] ? 5'sd2 : 5'sd0;   // 2*q_m[8]
    wire signed [4:0] nq8_x2 = q_m[8] ? 5'sd0 : 5'sd2;  // 2*(~q_m[8])

    always_ff @(posedge clk) begin
        if (rst) begin
            cnt  <= 5'sd0;
            tmds <= 10'b0;
        end else if (video_enable) begin
            if (cnt == 0 || diff == 0) begin
                tmds[9]   <= ~q_m[8];
                tmds[8]   <= q_m[8];
                tmds[7:0] <= q_m[8] ? q_m[7:0] : ~q_m[7:0];
                cnt       <= q_m[8] ? (cnt + diff) : (cnt - diff);
            end else if ((cnt > 0 && diff > 0) || (cnt < 0 && diff < 0)) begin
                // disparity would get worse so invert
                tmds[9]   <= 1'b1;
                tmds[8]   <= q_m[8];
                tmds[7:0] <= ~q_m[7:0];
                cnt       <= cnt + q8_x2 - diff;
            end else begin
                tmds[9]   <= 1'b0;
                tmds[8]   <= q_m[8];
                tmds[7:0] <= q_m[7:0];
                cnt       <= cnt - nq8_x2 + diff;
            end
        end else begin
            cnt <= 5'sd0;
            case (control)
                2'b00: tmds <= 10'b1101010100;
                2'b01: tmds <= 10'b0010101011;
                2'b10: tmds <= 10'b0101010100;
                2'b11: tmds <= 10'b1010101011;
            endcase
        end
    end

endmodule //end tmds_encoder
`default_nettype wire
