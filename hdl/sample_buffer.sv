module sample_buffer (
    input wire clk, // 100 Mhz
    input wire rst,

    input wire signed [15:0] sample_in, // signed 16 bit sample from I2S Receive
    input wire sample_valid, 

    input wire data_ready,
    
    output logic signed [15:0] data_out,
    output logic data_valid,
    output logic data_last
);

    typedef enum logic [1:0] {
        FILLING,
        READ_WAIT,
        READING
    } state_t;

    state_t state;

    logic signed [15:0] memory [0:1023];

    logic [9:0] write_ptr;
    logic [9:0] read_ptr;


    always_ff @(posedge clk) begin
        if (rst) begin
            write_ptr <= 0;
            read_ptr <= 0;

            data_valid <= 0;
            data_last <= 0;

            state <= FILLING;

        end else begin

            case (state)
                FILLING: begin
                    if (sample_valid) begin
                        memory[write_ptr] <= sample_in;
                        write_ptr <= write_ptr + 1'b1;

                        if (write_ptr == 1023) begin
                            state <= READ_WAIT;
                        end
                    end
                end

                READ_WAIT: begin
                    data_out <= memory[read_ptr];
                    data_valid <= 1;
                    state <= READING;

                    data_last <= (read_ptr == 1023);
                end

                READING: begin

                    if (data_valid && data_ready) begin
                        read_ptr <= read_ptr + 1'b1;
                        data_valid <= 0;
                        data_last <= 0;

                        if (read_ptr == 1023) begin
                            state <= FILLING;
                        end else begin
                            state <= READ_WAIT;
                        end
                    end

                end

                default: begin

                end

            endcase

        end
    end

endmodule