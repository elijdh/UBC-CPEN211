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

    logic [3:0] A_reg, B_reg;
    logic [4:0] total;

    always_ff @(posedge KEY[1]) begin
        if (!KEY[0]) begin
            A_reg <= 0;
            B_reg <= 0;
        end else begin
            if (SW[9]) A_reg <= SW[3:0];
            if (SW[8]) B_reg <= SW[3:0];
        end
    end

    assign total = A_reg + B_reg;
    assign LEDR  = SW;

    sevenseg hexA(.data(A_reg),       .segments(HEX5));
    sevenseg hexB(.data(B_reg),       .segments(HEX3));
    sevenseg sum0(.data(total[3:0]),  .segments(HEX0));
    sevenseg sum1(.data({3'b000,total[4]}), .segments(HEX1));

    assign HEX4 = 7'b1111111;
    assign HEX2 = 7'b1111111;
endmodule
