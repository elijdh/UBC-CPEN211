module testbench;
		logic       opb5;
		logic [2:0] funct3;
		logic       funct7b5;
		logic [1:0] ALUOp;
		logic [2:0] ALUControl;
		logic [2:0] ALUControlExpected;
		logic clk, reset;
		int unsigned vectornum, errors;
		logic [9:0] testvectors [0:1023];

aludec dut(.opb5(opb5), .funct3(funct3), .funct7b5(funct7b5), .ALUOp(ALUOp), .ALUControl(ALUControl));

always 
		begin 
				clk = 1; #5; 
				clk = 0; #5; 
		end

initial 
		begin
				$readmemb("testbench.tv", testvectors);
				vectornum = 0; 
				errors = 0;
				reset = 1; #22; 
				reset = 0;
		end

always @(posedge clk) 
		begin
				#1;
				{ALUOp, funct3, opb5, funct7b5, ALUControlExpected} = testvectors[vectornum];
		end

always @(negedge clk) begin
		if (!reset) begin
				if (testvectors[vectornum] === 10'bx) begin
						$display("%0d tests completed with %0d errors", vectornum, errors);
						$stop;
				end

				if (ALUControl !== ALUControlExpected) begin
						$display("ERROR @vec %0d: ALUOp=%b funct3=%b {op5,f7b5}=%b%b  got=%b  exp=%b",
								 vectornum, ALUOp, funct3, opb5, funct7b5, ALUControl, ALUControlExpected);
						errors++;
						end
						vectornum++;
				end
		end
endmodule
