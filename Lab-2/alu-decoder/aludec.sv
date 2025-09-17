module aludec(
    input  logic       opb5,
    input  logic [2:0] funct3,
    input  logic       funct7b5,
    input  logic [1:0] ALUOp,   
    output logic [2:0] ALUControl
);

  logic A1, A0, f2, f1, f0, o, g;
  assign {A1, A0} = ALUOp;
  assign {f2, f1, f0} = funct3;
  assign o = opb5;
  assign g = funct7b5;

  logic nA1, nA0, nf2, nf1, nf0;
  not UinvA1(nA1, A1);
  not UinvA0(nA0, A0);
  not Uinvf2(nf2, f2);
  not Uinvf1(nf1, f1);
  not Uinvf0(nf0, f0);

  logic ALU10;
  and U_ALU10(ALU10, A1, nA0);

  logic F000, F010, F110;
  and U_F000(F000, nf2, nf1, nf0);
  and U_F010(F010, nf2,  f1, nf0);
  and U_F110(F110,  f2,  f1, nf0);

  and U_C2(ALUControl[2], ALU10, F010);

  and U_C1(ALUControl[1], ALU10, f2, f1);

  logic SUB_op01, SUB_rtype, OR_term, SLT_term;
  and U_SUBop01 (SUB_op01,  nA1, A0);
  and U_SUBrtype(SUB_rtype, ALU10, F000, o, g);
  and U_ORterm  (OR_term,   ALU10, F110);
  and U_SLTterm (SLT_term,  ALU10, F010);
  or  U_C0(ALUControl[0], SUB_op01, SUB_rtype, OR_term, SLT_term);
endmodule
