module sevenseg( 	input logic [3:0] data,
						output logic [6:0] segments // 6 = g ... 0 = a
);

	always_comb begin
		unique case (data)
			4'h0: segments = 7'b1000000; // 0, hex=40
			4'h1: segments = 7'b1111001; // 1, hex=79
			4'h2: segments = 7'b0100100; // 2, hex=24
			4'h3: segments = 7'b0110000; // 3, hex=30 
			4'h4: segments = 7'b0011001; // 4, hex=19
			4'h5: segments = 7'b0010010; // 5, hex=12
			4'h6: segments = 7'b0000010; // 6, hex=02
			4'h7: segments = 7'b1111000; // 7, hex=78
			4'h8: segments = 7'b0000000; // 8, hex=00
			4'h9: segments = 7'b0011000; // 9, hex=18
			4'hA: segments = 7'b0001000; // A, hex=08
			4'hB: segments = 7'b0000011; // B, hex=03
			4'hC: segments = 7'b0100111; // C, hex=27
			4'hD: segments = 7'b0100001; // D, hex=21
			4'hE: segments = 7'b0000110; // E, hex=06
			4'hF: segments = 7'b0001110; // F, hex=0E
			default: segments = 7'b1111111;
		endcase
	end
endmodule
