module safe(
	input  logic        MAX10_CLK1_50,
	input  logic [1:0]  KEY,
	input  logic [9:0]  SW,
	output logic [9:0]  LEDR,
	output logic [7:0]  HEX5, HEX4, HEX3, HEX2, HEX1, HEX0
);

	logic [9:0] PASSWORD, ATTEMPT, diff;
	logic LOCKED, MATCH;
	logic [3:0] HINT;
	logic savePW, saveAT;
	logic [3:0] PRESENT_STATE;

	always_comb begin
		MATCH = (ATTEMPT == PASSWORD);
		diff = SW ^ PASSWORD;
		HINT = diff[0] + diff[1] + diff[2] + diff[3] + diff[4] +
		diff[5] + diff[6] + diff[7] + diff[8] + diff[9];
	end

	always_ff @(posedge MAX10_CLK1_50) begin
		if (~KEY[0]) begin  
			PASSWORD <= 10'b0;
			ATTEMPT  <= 10'b1111111111;
		end else begin
			if (savePW) PASSWORD <= SW;
			if (saveAT) ATTEMPT <= SW;
		end
	end

	fsm_synth u_fsm(
		.clk(MAX10_CLK1_50),
		.RESETN(KEY[0]),
		.ENTER(KEY[1]),
		.MATCH(MATCH),
		.LOCKED(LOCKED),
		.savePW(savePW),
		.saveAT(saveAT),
		.present_state(PRESENT_STATE)
	);
	
	localparam logic [47:0] OPEN_DISPLAY   = 48'hFC_C0_8C_86_AB_F7;
	localparam logic [47:0] LOCKED_DISPLAY = 48'hC7_C0_C6_89_86_C0;
	logic [47:0] display_value;

	always_comb begin
		if (LOCKED)
			display_value = LOCKED_DISPLAY;
		else
			display_value = OPEN_DISPLAY;
	end

	assign {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0} = display_value;

	assign LEDR[3:0] = HINT;
	assign LEDR[9:4] = PRESENT_STATE;

endmodule
