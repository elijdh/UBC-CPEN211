module ALU8 (
    input  logic [3:0] sw_a4,      // raw 4-bit from switches
    input  logic [3:0] sw_b4,      // raw 4-bit from switches
    input  logic [1:0] aluOp,      // 00=ADD, 01=SUB, 10=MUL, 11=AND
    output logic [7:0] A_disp,     // to HEX5/HEX4
    output logic [7:0] B_disp,     // to HEX3/HEX2
    output logic [7:0] R_out,      // to HEX1/HEX0
    output logic       N, Z, C, B, Vplus, Vminus // to LEDR
);

    // Sign-extend 4 -> 8
    logic signed [7:0] A_s, B_s;
    logic        [7:0] A_u, B_u;
    assign A_s = {{4{sw_a4[3]}}, sw_a4};
    assign B_s = {{4{sw_b4[3]}}, sw_b4};
    assign A_u = A_s;
    assign B_u = B_s;

    // For displays
    assign A_disp = A_s;
    assign B_disp = B_s;

    // Core results
    logic [8:0] add9;  // 9 bits to catch carry
    logic [8:0] sub9;  // 9 bits to catch borrow via carry logic
    logic [15:0] mul16;
    logic [7:0] and8;
    logic [7:0] R;

    // Unsigned add/sub in 9 bits
    assign add9 = {1'b0, A_u} + {1'b0, B_u};         // carry-out in add9[8]
    assign sub9 = {1'b0, A_u} + {1'b0, (~B_u)} + 9'd1; // two's complement: A + (~B) + 1
    assign mul16 = A_s * B_s; // low 8 bits used
    assign and8  = A_u & B_u;

    always_comb begin
        unique case (aluOp)
            2'b00: R = add9[7:0];           // ADD
            2'b01: R = sub9[7:0];           // SUB
            2'b10: R = mul16[7:0];          // MUL (low 8 bits)
            2'b11: R = and8;                // AND (bitwise)
            default: R = 8'h00;
        endcase
    end

    // Result output
    assign R_out = R;

    // Flags (computed from the selected operation/result)
    // N, Z always valid on R
    assign N = R[7];
    assign Z = (R == 8'h00);

    // Unsigned carry/borrow meaningful for add/sub
    assign C = (aluOp == 2'b00) ? add9[8] : 1'b0;         // carry out from add
    // Borrow = ~carry when performing A + (~B) + 1; in pure unsigned, A<B implies borrow
    assign B = (aluOp == 2'b01) ? (A_u < B_u) : 1'b0;

    // Signed overflow:
    // For ADD: (~(A7^B7)) & (R7^A7)
    assign Vplus  = (aluOp == 2'b00) ? ((~(A_s[7] ^ B_s[7])) & (R[7] ^ A_s[7])) : 1'b0;
    // For SUB: (A7^B7) & (R7^A7)  (since A - B = A + (-B))
    assign Vminus = (aluOp == 2'b01) ? ((A_s[7] ^ B_s[7]) & (R[7] ^ A_s[7])) : 1'b0;

endmodule
