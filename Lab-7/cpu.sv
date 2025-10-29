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

  // Regfile
  logic [7:0] dataB_raw;
  logic [7:0] dataW;                 // write data to rA (when wrA=1)
  regfile RF (
    .clk(clk), .rst_n(rst_n),
    .WE(wrA), .selA(selA), .selB(selB),
    .dataW(dataW), .dataA(dataA), .dataB(dataB_raw)
  );

  // Immediate (+1)
  // Use imm=1 to feed +1 into ALU B (INC/DEC). Decrement is SUB with imm=1.
  logic [7:0] imm8 = 8'h01;

  // ALU B operand selection 
  logic [7:0] B_for_alu;
  assign B_for_alu = imm ? imm8 : dataB_raw;

  // ALU 
  logic [7:0] R_alu;
  logic [5:0] CC_alu;
  alu UALU (.A(dataA), .B(B_for_alu), .aluOp(aluOp), .R(R_alu), .CC(CC_alu));
  assign CC = CC_alu;

  // Memory & OutReg 
  // 128 x 8 memory (no reset per spec) + latched OutReg
  logic [7:0] mem [0:127];
  logic [7:0] outReg_q;
  wire  [6:0] addr7 = dataB_raw[6:0];
  wire        isIO  = dataB_raw[7];   // 1 => OutReg (>=128), 0 => Memory
  wire [7:0]  mem_rd = mem[addr7];

  // Result BUS (to HEX1/0) 
  // selR: 00->A, 01->B, 10->ALU, 11->(imm ? IMM : MEM)
  logic [7:0] result_bus;
  always_comb begin
    unique case (selR)
      2'b00: result_bus = dataA;
      2'b01: result_bus = dataB_raw;
      2'b10: result_bus = R_alu;
      2'b11: result_bus = (imm ? imm8 : mem_rd);
      default: result_bus = 8'h00;
    endcase
  end
  assign result = result_bus;     // HEX1/0 shows the Result bus

  // STORE to Memory / OutReg
  // STORE when: wrA=0, selR=00 (Result=A), imm=0
  wire do_store = (~wrA) & (~imm) & (selR == 2'b00);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      outReg_q <= 8'h00;         // memory is NOT reset
    end else if (do_store) begin
      if (isIO)  outReg_q   <= result_bus; // address >= 128 -> OutReg
      else       mem[addr7] <= result_bus; // address < 128  -> Memory
    end
  end

  // Regfile writeback 
  // When wrA=1, regfile writes rA <= result_bus on this same edge.
  assign dataW = result_bus;

  // External outputs 
  assign outReg = outReg_q;

endmodule
