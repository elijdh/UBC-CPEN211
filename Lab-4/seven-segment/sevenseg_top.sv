module sevenseg_top(
    input  logic [3:0] SW,
    output logic [6:0] HEX0
);

    sevenseg dut (
        .data(SW),
        .segments(HEX0)
    );

endmodule
