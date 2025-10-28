module cpu(
	input logic clk,
	input logic rst_n,
	input logic wrA,
	input logic [1:0] selA,
	input logic [1:0] selB,
	input logic [1:0] aluOp,
	input logic imm,
	input logic [1:0] selR,
	output logic [7:0] dataA,
	output logic [7:0] outReg,
	output logic [7:0] result,
	output logic [5:0] CC
);


endmodule
