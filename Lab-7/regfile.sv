module regfile(
	input logic clk,
	input logic rst_n,
	input logic WE,
	input logic [1:0] selA,
	input logic [1:0] selB,
	input logic [7:0] dataW,
	output logic [7:0] dataA,
	output logic [7:0] dataB
);
	logic [7:0] R0, R1, R2, R3;

	// Decode write enable to one-hot (gated by WE)
	logic [3:0] we_dec;
	always_comb begin
		we_dec = 4'b0000;
		if (WE) begin
			unique case (selA)
				2'd0: we_dec = 4'b0001;
				2'd1: we_dec = 4'b0010;
				2'd2: we_dec = 4'b0100;
				2'd3: we_dec = 4'b1000;
			endcase
		end
	end

	// Synchronous write, async reset (active-low)
	always_ff @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			R0 <= 8'b0;
			R1 <= 8'b0;
			R2 <= 8'b0;
			R3 <= 8'b0;
		end else begin
			if (we_dec[0]) R0 <= dataW;
			if (we_dec[1]) R1 <= dataW;
			if (we_dec[2]) R2 <= dataW;
			if (we_dec[3]) R3 <= dataW;
		end
	end

	// Asynchronous read ports
	always_comb begin
		unique case (selA)
			2'd0: dataA = R0;
			2'd1: dataA = R1;
			2'd2: dataA = R2;
			2'd3: dataA = R3;
		endcase
	end

	always_comb begin
		unique case (selB)
			2'd0: dataB = R0;
			2'd1: dataB = R1;
			2'd2: dataB = R2;
			2'd3: dataB = R3;
		endcase
	end
endmodule
