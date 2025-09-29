module calc_top(
    input  logic [9:0] SW,
    input  logic [1:0] KEY,
    output logic [9:0] LEDR,
    output logic [6:0] HEX5,
    output logic [6:0] HEX4,
    output logic [6:0] HEX3,
    output logic [6:0] HEX2,
    output logic [6:0] HEX1,
    output logic [6:0] HEX0
);
    logic [3:0] regA, regB;
    logic [4:0] sum;

    always_ff @(posedge KEY[1]) begin
        if (!KEY[0]) begin
            regA <= 4'd0;
            regB <= 4'd0;
        end else begin
            if (SW[9]) regA <= SW[3:0];
            if (SW[8]) regB <= SW[3:0];
        end
    end

    assign sum = regA + regB;
    assign LEDR = SW;

    // Displays
    sevenseg dispA(.data(regA), .segments(HEX5));
    sevenseg dispB(.data(regB), .segments(HEX3));
    sevenseg dispSumLo(.data(sum[3:0]), .segments(HEX0));
    sevenseg dispSumHi(.data({3'b000, sum[4]}), .segments(HEX1));

    assign HEX4 = 7'b1111111; // off
    assign HEX2 = 7'b1111111; // off
endmodule
