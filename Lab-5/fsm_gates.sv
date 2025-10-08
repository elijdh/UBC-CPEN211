module fsm_gates(
	input  logic clk,
	input  logic RESETN,
	input  logic ENTER,
	input  logic MATCH,
	output logic LOCKED,
	output logic savePW,
	output logic saveAT,
	output logic [2:0] present_state
);

	logic [2:0] current_state, next_state;
	logic Q2, Q1, Q0, D2, D1, D0, E;

	assign E = ~ENTER;

	assign {Q2, Q1, Q0} = current_state;

	always_comb begin
		D2 = 1'b0;
		D1 = (~Q1 & Q0 & ~E) | (Q1 & ~Q0) | (Q1 & Q0 & (~MATCH | E));
		D0 = E;
	end

	assign next_state = {D2, D1, D0};

	always_comb begin
		LOCKED = Q1;
		savePW = ~Q1 & Q0;
		saveAT = Q1 & Q0;
	end

	always_ff @(posedge clk) begin
		if (~RESETN)
			current_state <= 3'b000; 
		else
			current_state <= next_state;
	end

	assign present_state = current_state;

endmodule
