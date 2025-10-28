module alu(
	input logic [7:0] A,
	input logic [7:0] B,
	input logic [1:0] aluOp,
	output logic [7:0] R,
	output logic [5:0] CC
);

	// treat same bits as signed when deriving overflow flags
	logic signed [7:0] As, Bs;

	// intermediate wide results
	logic [8:0]  add9;
	logic [8:0]  sub9;
	logic [15:0] mul16;
	logic [7:0]  and8;

	assign As = A;
	assign Bs = B;

	assign add9  = {1'b0, A} + {1'b0, B};          // capture carry
	assign sub9  = {1'b0, A} + {1'b0, ~B} + 9'd1;  // A - B
	assign mul16 = As * Bs;                         // signed multiply; use low byte
	assign and8  = A & B;

	// operation select
	always_comb begin
		unique case (aluOp)
			2'b00: R = add9[7:0];     // ADD
			2'b01: R = sub9[7:0];     // SUB
			2'b10: R = mul16[7:0];    // MUL (low 8 bits)
			2'b11: R = and8;          // AND (bitwise)
			default: R = 8'h00;
		endcase
	end

	// flags
	logic N, Z, C, Bflag, Vplus, Vminus;
	assign N = R[7];
	assign Z = (R == 8'h00);
	assign C = (aluOp == 2'b00) ? add9[8]     : 1'b0;       // unsigned carry for ADD
	assign Bflag = (aluOp == 2'b01) ? (A < B) : 1'b0;       // unsigned borrow for SUB
	// signed overflow:
	assign Vplus  = (aluOp == 2'b00) ? ((~(As[7]^Bs[7])) & (R[7]^As[7])) : 1'b0; // ADD
	assign Vminus = (aluOp == 2'b01) ? ( (As[7]^Bs[7])  & (R[7]^As[7])) : 1'b0; // SUB

	assign CC = {N, Z, C, Bflag, Vplus, Vminus};
endmodule
