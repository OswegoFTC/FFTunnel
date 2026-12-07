`timescale 1ns / 1ps
`default_nettype none

// adds speed to phase once per frame
// The rings repeat every 64 px so phase is 6 bits
module phase_acc (
    input  wire        clk,
    input  wire        rst,
    input  wire        new_frame,
    input  wire  [3:0] speed,       // px per frame (0 = stopped, 15 = fastest)
    output logic [5:0] phase
);

    always_ff @(posedge clk) begin
        if (rst)            phase <= 6'd0;
        else if (new_frame) phase <= phase + speed;
    end

endmodule

`default_nettype wire
