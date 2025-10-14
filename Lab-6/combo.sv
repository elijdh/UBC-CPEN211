module combo (
    input  logic        clk,
    input  logic        RESETN,       // active-low reset
    input  logic        valid,        // high when keycode is stable for >=3 cycles
    input  logic [3:0]  keycode,      // key from keyboard module
    output logic [6:0]  HEX5, HEX4, HEX3, HEX2, HEX1, HEX0  // seven-segment displays
);

    // FSM State Encoding
    typedef enum logic [2:0] {
        S_OPEN,        // safe is open, waiting to be locked
        S_LOCK_ENTRY,  // entering password to lock
        S_LOCKED,      // safe locked, waiting for unlock
        S_UNLOCK_ENTRY,// entering password to unlock
        S_CHECK,       // comparing entered vs saved
        S_ERROR        // wrong password
    } state_t;

    state_t state, next_state;

    // Internal Registers
    logic [3:0] saved_pw [0:5];     // stored 6-digit password
    logic [3:0] entered_pw [0:5];   // current entry
    integer     index;              // counts digits entered (0-5)
    logic       match;              // comparison result
    logic       confirm;            // # pressed (keycode = 4'hE)
    logic       cancel;             // * pressed (keycode = 4'hF)
    logic [3:0] digit;

    // Synchronize valid/keycode for metastability protection
    logic [3:0] key_ff1, key_ff2;
    logic       valid_ff1, valid_ff2;

    always_ff @(posedge clk or negedge RESETN) begin
        if (!RESETN) begin
            key_ff1   <= 4'h0;
            key_ff2   <= 4'h0;
            valid_ff1 <= 1'b0;
            valid_ff2 <= 1'b0;
        end else begin
            key_ff1   <= keycode;
            key_ff2   <= key_ff1;
            valid_ff1 <= valid;
            valid_ff2 <= valid_ff1;
        end
    end

    // stable, synchronized signals
    wire [3:0] key_s   = key_ff2;
    wire       valid_s = valid_ff2;

    // Input decode
    assign confirm = (key_s == 4'hE); // #
    assign cancel  = (key_s == 4'hF); // *
    assign digit   = key_s;

    // Sequential FSM
    always_ff @(posedge clk or negedge RESETN) begin
        if (!RESETN) begin
            state <= S_OPEN;
            index <= 0;
        end else
            state <= next_state;
    end

    // record digits when valid key received
    always_ff @(posedge clk) begin
        if (!RESETN) begin
            index <= 0;
        end else if (valid_s) begin
            case (state)
                S_LOCK_ENTRY, S_UNLOCK_ENTRY: begin
                    if (cancel) begin
                        index <= 0;
                    end else if (confirm) begin
                        index <= index; // handled in next_state logic
                    end else if (index < 6) begin
                        entered_pw[index] <= digit;
                        index <= index + 1;
                    end
                end
                default: index <= index;
            endcase
        end
    end

    // Combinational next-state logic
    always_comb begin
        next_state = state;

        case (state)
            // Safe is open
            S_OPEN: begin
                if (valid_s && confirm) next_state = S_LOCK_ENTRY;
            end

            // Enter 6-digit password to lock
            S_LOCK_ENTRY: begin
                if (valid_s && cancel) next_state = S_LOCK_ENTRY; // restart handled above
                else if (valid_s && confirm && index == 6) next_state = S_LOCKED;
            end

            // Locked, waiting to unlock
            S_LOCKED: begin
                if (valid_s && confirm) next_state = S_UNLOCK_ENTRY;
            end

            // Enter 6-digit password to unlock
            S_UNLOCK_ENTRY: begin
                if (valid_s && cancel) next_state = S_UNLOCK_ENTRY;
                else if (valid_s && confirm && index == 6) next_state = S_CHECK;
            end

            // Compare entered vs stored
            S_CHECK: begin
                if (match) next_state = S_OPEN;
                else       next_state = S_ERROR;
            end

            // Wrong password
            S_ERROR: begin
                if (valid_s && cancel) next_state = S_LOCKED;
            end
        endcase
    end

    // Password storage and comparison
    integer i;
    always_ff @(posedge clk or negedge RESETN) begin
        if (!RESETN)
            for (i = 0; i < 6; i++) saved_pw[i] <= 4'h0;
        else if (state == S_LOCK_ENTRY && valid_s && confirm && index == 6)
            for (i = 0; i < 6; i++) saved_pw[i] <= entered_pw[i];
    end

    always_comb begin
        match = 1'b1;
        for (i = 0; i < 6; i++)
            if (entered_pw[i] != saved_pw[i])
                match = 1'b0;
    end

    // Seven-segment display
    function automatic [6:0] seg(input [3:0] n);
        case (n)
            4'h0: seg = 7'b1000000;
            4'h1: seg = 7'b1111001;
            4'h2: seg = 7'b0100100;
            4'h3: seg = 7'b0110000;
            4'h4: seg = 7'b0011001;
            4'h5: seg = 7'b0010010;
            4'h6: seg = 7'b0000010;
            4'h7: seg = 7'b1111000;
            4'h8: seg = 7'b0000000;
            4'h9: seg = 7'b0010000;
            4'hA: seg = 7'b0001000;
            4'hB: seg = 7'b0000011;
            4'hC: seg = 7'b1000110;
            4'hD: seg = 7'b0100001;
            4'hE: seg = 7'b0000110;
            4'hF: seg = 7'b0001110;
        endcase
    endfunction

    // word displays
    localparam [6:0] O = 7'b1000000;
    localparam [6:0] P = 7'b0001100;
    localparam [6:0] E = 7'b0000110;
    localparam [6:0] N = 7'b0101011;
    localparam [6:0] L = 7'b1000111;
    localparam [6:0] C = 7'b1000110;
    localparam [6:0] H = 7'b0001001;
    localparam [6:0] D = 7'b0100001;
    localparam [6:0] blank = 7'b1111111;

    always_comb begin
        // default blanks
        HEX5 = blank; HEX4 = blank; HEX3 = blank;
        HEX2 = blank; HEX1 = blank; HEX0 = blank;

        unique case (state)
            S_OPEN:        {HEX5,HEX4,HEX3,HEX2,HEX1,HEX0} = {blank,O,P,E,N,blank,blank};
            S_LOCKED:      {HEX5,HEX4,HEX3,HEX2,HEX1,HEX0} = {L,O,C,H,E,D};
            S_LOCK_ENTRY,
            S_UNLOCK_ENTRY: begin
                HEX5 = (index>0)? seg(entered_pw[0]) : blank;
                HEX4 = (index>1)? seg(entered_pw[1]) : blank;
                HEX3 = (index>2)? seg(entered_pw[2]) : blank;
                HEX2 = (index>3)? seg(entered_pw[3]) : blank;
                HEX1 = (index>4)? seg(entered_pw[4]) : blank;
                HEX0 = (index>5)? seg(entered_pw[5]) : blank;
            end
            S_ERROR:       {HEX5,HEX4,HEX3,HEX2,HEX1,HEX0} = {blank,E,R,R,O,R};
        endcase
    end
endmodule
