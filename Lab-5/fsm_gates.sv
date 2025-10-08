module fsm_gates(
    input  logic clk,
    input  logic RESETN,
    input  logic ENTER,
    output logic LOCKED,
    output logic savePW,
    output logic saveAT,
    output logic [3:0] present_state
);

    assign LOCKED = 1'b0;
    assign savePW = 1'b0;
    assign saveAT = 1'b0;
    assign present_state = 4'b0;
endmodule
