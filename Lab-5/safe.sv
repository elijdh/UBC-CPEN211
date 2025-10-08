module safe(
    input  logic        MAX10_CLK1_50,   // 50 MHz clock
    input  logic [1:0]  KEY,             // KEY[0] = RESETN (active low), KEY[1] = ENTER
    input  logic [9:0]  SW,              // user input
    output logic [9:0]  LEDR,            // LEDs
    output logic [6:0]  HEX5, HEX4, HEX3, HEX2, HEX1, HEX0 // displays
);

    logic [9:0] PASSWORD, ATTEMPT;
    logic LOCKED, MATCH;
    logic [3:0] HINT;
    logic savePW, saveAT;
    logic [3:0] PRESENT_STATE;

    always_comb begin
        MATCH = (ATTEMPT == PASSWORD);
        HINT = $countones(SW ^ PASSWORD);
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

    fsm_gates u_fsm(
        .clk(MAX10_CLK1_50),
        .RESETN(KEY[0]),
        .ENTER(KEY[1]),
        .LOCKED(LOCKED),
        .savePW(savePW),
        .saveAT(saveAT),
        .present_state(PRESENT_STATE)
    );

endmodule
