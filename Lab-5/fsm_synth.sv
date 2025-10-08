module fsm_synth(
    input  logic clk,
    input  logic RESETN,
    input  logic ENTER,
    input  logic MATCH,
    output logic LOCKED,
    output logic savePW,
    output logic saveAT,
    output logic [2:0] present_state
);

    typedef enum logic [2:0] {
        S_OPEN_WAIT    = 3'b000,
        S_OPEN_HELD    = 3'b001,
        S_LOCKED_WAIT  = 3'b010,
        S_LOCKED_HELD  = 3'b011
    } state_t;

    state_t current_state, next_state;

    logic match_sync;
    always_ff @(posedge clk) begin
        if (~RESETN)
            match_sync <= 1'b0;
        else
            match_sync <= MATCH;
    end

    always_comb begin
        LOCKED  = 0;
        savePW  = 0;
        saveAT  = 0;

        case (current_state)
            S_OPEN_WAIT:    LOCKED = 0;
            S_OPEN_HELD:    begin LOCKED = 0; savePW = 1; end
            S_LOCKED_WAIT:  LOCKED = 1;
            S_LOCKED_HELD:  begin LOCKED = 1; saveAT = 1; end
        endcase
    end

    always_comb begin
        next_state = current_state;
        case (current_state)
            S_OPEN_WAIT:    if (~ENTER) next_state = S_OPEN_HELD;
            S_OPEN_HELD:    if (ENTER)  next_state = S_LOCKED_WAIT;
            S_LOCKED_WAIT:  if (~ENTER) next_state = S_LOCKED_HELD;
            S_LOCKED_HELD:  if (ENTER)  next_state = (match_sync ? S_OPEN_WAIT : S_LOCKED_WAIT);
        endcase
    end

    always_ff @(posedge clk) begin
        if (~RESETN)
            current_state <= S_OPEN_WAIT;
        else
            current_state <= next_state;
    end

    assign present_state = current_state;

endmodule
