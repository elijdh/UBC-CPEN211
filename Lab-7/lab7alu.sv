// Active-LOW seven-seg with DP on bit[7].

module lab7alu (
    input  logic        MAX10_CLK1_50,            // unused here
    input  logic [9:0]  SW,                       // [3:0]=A4, [7:4]=B4, [9:8]=aluOp
    output logic [9:0]  LEDR,                     // {N,Z,C,Borrow,Vplus,Vminus} -> [5:0]
    output logic [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);

    // Inputs
    logic [3:0] A4;
    logic [3:0] B4;
    logic [1:0] aluOp;
    assign A4    = SW[3:0];
    assign B4    = SW[7:4];
    assign aluOp = SW[9:8];

    // Sign-extend 4->8
    logic signed [7:0] A_s, B_s;
    logic        [7:0] A_u, B_u;
    assign A_s = {{4{A4[3]}}, A4};
    assign B_s = {{4{B4[3]}}, B4};
    assign A_u = A_s;          // same bits, different interpretation when needed
    assign B_u = B_s;

    // Core ops
    logic [8:0]  add9;
    logic [8:0]  sub9;
    logic [15:0] mul16;
    logic [7:0]  and8;
    assign add9  = {1'b0, A_u} + {1'b0, B_u};
    assign sub9  = {1'b0, A_u} + {1'b0, ~B_u} + 9'd1;   // A - B
    assign mul16 = A_s * B_s;                           // low 8 bits used
    assign and8  = A_u & B_u;

    // Result mux
    logic [7:0] R;
    always_comb begin
        unique case (aluOp)
            2'b00: R = add9[7:0];   // ADD
            2'b01: R = sub9[7:0];   // SUB
            2'b10: R = mul16[7:0];  // MUL (low 8)
            2'b11: R = and8;        // AND
            default: R = 8'h00;
        endcase
    end

    // Flags
    logic N, Z, C, Borrow, Vplus, Vminus;
    assign N = R[7];
    assign Z = (R == 8'h00);
    assign C = (aluOp == 2'b00) ? add9[8]          : 1'b0;        // carry on ADD
    assign Borrow = (aluOp == 2'b01) ? (A_u < B_u) : 1'b0;        // borrow on SUB
    assign Vplus  = (aluOp == 2'b00) ? ((~(A_s[7]^B_s[7])) & (R[7]^A_s[7])) : 1'b0;
    assign Vminus = (aluOp == 2'b01) ? ( (A_s[7]^B_s[7])  & (R[7]^A_s[7])) : 1'b0;

    // LEDs
    always_comb begin
        LEDR = '0;
        LEDR[5] = N;
        LEDR[4] = Z;
        LEDR[3] = C;
        LEDR[2] = Borrow;
        LEDR[1] = Vplus;
        LEDR[0] = Vminus;
    end

    // Seven-seg patterns
    // Active-LOW glyphs:
    localparam logic [7:0] SEG8_ZERO  = 8'b1100_0000; // "0", dp off
    localparam logic [7:0] SEG8_MINUS = 8'b1011_1111; // "-" (only middle segment "g" on), dp off
    localparam logic [7:0] SEG8_BLANK = 8'b1111_1111; // all off

    // magnitude of A and B for the display
    logic [3:0] A_abs, B_abs;
    assign A_abs = A4[3] ? (~A4 + 4'd1) : A4;  // two's-complement magnitude; -8 -> 8
    assign B_abs = B4[3] ? (~B4 + 4'd1) : B4;

    // Decode lower digits (A_abs/B_abs are 0..8, R nibbles are hex)
    logic [7:0] A_lo_dec, B_lo_dec, R_lo_hex, R_hi_hex;
    hex7seg8 uA_lo (.nib(A_abs), .seg_n(A_lo_dec));
    hex7seg8 uB_lo (.nib(B_abs), .seg_n(B_lo_dec));
    hex7seg8 uR_lo (.nib(R[3:0]),   .seg_n(R_lo_hex));
    hex7seg8 uR_hi (.nib(R[7:4]),   .seg_n(R_hi_hex));

    // A upper: '-' if negative else blank
    assign HEX5 = A4[3] ? SEG8_MINUS : SEG8_BLANK;
    // A lower: decimal magnitude (0..8)
    assign HEX4 = A_lo_dec;

    // B upper: '-' if negative else blank
    assign HEX3 = B4[3] ? SEG8_MINUS : SEG8_BLANK;
    // B lower: decimal magnitude (0..8)
    assign HEX2 = B_lo_dec;

    // R in hex
    assign HEX1 = R_hi_hex;
    assign HEX0 = R_lo_hex;


endmodule


module hex7seg8(
  input  logic [3:0] nib,
  output logic [7:0] seg_n
);
  always_comb begin
    unique case (nib)
      4'h0: seg_n=8'b11000000;
      4'h1: seg_n=8'b11111001;
      4'h2: seg_n=8'b10100100;
      4'h3: seg_n=8'b10110000;
      4'h4: seg_n=8'b10011001;
      4'h5: seg_n=8'b10010010;
      4'h6: seg_n=8'b10000010;
      4'h7: seg_n=8'b11111000;
      4'h8: seg_n=8'b10000000;
      4'h9: seg_n=8'b10010000;
      4'hA: seg_n=8'b10001000; // A
      4'hB: seg_n=8'b10000011; // b
      4'hC: seg_n=8'b11000110; // C
      4'hD: seg_n=8'b10100001; // d
      4'hE: seg_n=8'b10000110; // E
      4'hF: seg_n=8'b10001110; // F
      default: seg_n=8'b11111111; // all off
    endcase
  end
endmodule
