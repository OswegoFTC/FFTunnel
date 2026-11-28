
module tm_choice (
  input wire [7:0] d,
  output logic [8:0] q_m
  );

  wire [2:0] ones = d[7] + d[6] + d[5] + d[4] + d[3] + d[2] + d[1];
  wire use_xnor = ones[2];

  always_comb begin
    q_m[8] = ~use_xnor;
    q_m[0] = d[0];
    q_m[1] = (d[1] ^ q_m[0]) ^ use_xnor;
    q_m[2] = (d[2] ^ q_m[1]) ^ use_xnor;
    q_m[3] = (d[3] ^ q_m[2]) ^ use_xnor;
    q_m[4] = (d[4] ^ q_m[3]) ^ use_xnor;
    q_m[5] = (d[5] ^ q_m[4]) ^ use_xnor;
    q_m[6] = (d[6] ^ q_m[5]) ^ use_xnor;
    q_m[7] = (d[7] ^ q_m[6]) ^ use_xnor;
  end



endmodule //end tm_choice
