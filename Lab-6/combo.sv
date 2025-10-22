module combo(
  input  logic        MAX10_CLK1_50,
  input  logic [1:0]  KEY,                 // KEY[0] = active-low reset
  inout  wire  [15:0] ARDUINO_IO,
  output wire  [7:0]  HEX5, HEX4, HEX3, HEX2, HEX1, HEX0, // active-low gfedcba + dp
  output wire  [9:0]  LEDR
);

	// Pins from the keyboard board 
	wire        key_validn = ARDUINO_IO[12];      // active-low 'valid'
	wire [3:0]  key_code   = ARDUINO_IO[11:8];    // 0..9, A..D, E=#, F=*

	// Synchronizers
	logic kv1, kv2;  logic [3:0] kc1, kc2;
	always_ff @(posedge MAX10_CLK1_50) begin
		kv1 <= key_validn; kv2 <= kv1;
		kc1 <= key_code;   kc2 <= kc1;
	end
	
	wire        key_validn_sync = kv2;
	wire [3:0]  key_code_sync   = kc2;

	// One-cycle-after-fall sampling 
	logic kv_d, sample_arm, sample_now;
	always_ff @(posedge MAX10_CLK1_50) kv_d <= key_validn_sync;
	wire validn_fall = (kv_d==1'b1) && (key_validn_sync==1'b0);

	always_ff @(posedge MAX10_CLK1_50) begin
		if (!KEY[0]) begin
			sample_arm <= 1'b0;
			sample_now <= 1'b0;
		end else begin
			sample_now <= 1'b0;                 // default: no pulse
			if (validn_fall) sample_arm <= 1'b1; // arm on falling edge
			if (sample_arm && !key_validn_sync) begin
				sample_now <= 1'b1;               // fire exactly once, one cycle later
				sample_arm <= 1'b0;               // consume arm
			end
			if (key_validn_sync) sample_arm <= 1'b0; // release clears arm
		end
	end

	// Core FSM / data 
	localparam logic [3:0] KEY_HASH = 4'hE; // '#'
	localparam logic [3:0] KEY_STAR = 4'hF; // '*'
	localparam int DIGITS = 6;

	typedef enum logic [2:0] {
		S_OPEN_IDLE    = 3'd0,
		S_SET_ENTRY    = 3'd1,
		S_LOCKED_IDLE  = 3'd2,
		S_UNLOCK_ENTRY = 3'd3,
		S_CHECK        = 3'd4
	} state_t;

	state_t current_state, next_state;

	logic [3:0] pass_set  [DIGITS-1:0];
	logic [3:0] entry_buf [DIGITS-1:0];
	logic [2:0] entry_len;   // 0..6
	logic       locked;

	// next-state
	wire is_digit_now = (key_code_sync != KEY_HASH) && (key_code_sync != KEY_STAR);

	// match comparator
	logic match;
	always_comb begin
		match = 1'b1;
		for (int i=0;i<DIGITS;i++)
		if (entry_buf[i] != pass_set[i]) match = 1'b0;
	end

	// next-state logic (uses 'match' directly)
	always_comb begin
		next_state = current_state;
		unique case (current_state)
			S_OPEN_IDLE:    
				if (sample_now && is_digit_now)                      
					next_state = S_SET_ENTRY;
			S_SET_ENTRY:    
				if (sample_now) begin
					if (key_code_sync==KEY_STAR)                     
						next_state = S_OPEN_IDLE;
					else if (key_code_sync==KEY_HASH && entry_len==DIGITS)
						next_state = S_LOCKED_IDLE;
				end
			S_LOCKED_IDLE:  
				if (sample_now && is_digit_now)                      
						next_state = S_UNLOCK_ENTRY;
			S_UNLOCK_ENTRY: 
				if (sample_now) begin
					if (key_code_sync==KEY_STAR)                      
						next_state = S_LOCKED_IDLE;
					else if (key_code_sync==KEY_HASH && entry_len==DIGITS)
						next_state = S_CHECK;
				end
			S_CHECK:        
				next_state = match ? S_OPEN_IDLE : S_LOCKED_IDLE;
			default:        
				next_state = S_OPEN_IDLE;
		endcase
	end

	// state/data registers
	always_ff @(posedge MAX10_CLK1_50) begin
		if (!KEY[0]) begin
			current_state <= S_OPEN_IDLE;
			locked <= 1'b0;
			entry_len <= '0;
			for (int i=0;i<DIGITS;i++) begin
				pass_set[i]  <= 4'h0;
				entry_buf[i] <= 4'h0;
			end
		end else begin
			current_state <= next_state;

		// collect digits only in entry states
		if (current_state==S_OPEN_IDLE || current_state==S_SET_ENTRY || current_state==S_UNLOCK_ENTRY || current_state==S_LOCKED_IDLE) begin
			if (sample_now) begin
				if (key_code_sync==KEY_STAR) begin
					entry_len <= '0;
					for (int i=0;i<DIGITS;i++) 
						entry_buf[i] <= 4'h0;
				end else if (key_code_sync!=KEY_HASH && entry_len<DIGITS) begin
					entry_buf[entry_len] <= key_code_sync;
					entry_len <= entry_len + 1;
				end
			end
		end else begin
		   // Clear only when we LEAVE an entry state
			if ( (current_state==S_SET_ENTRY || current_state==S_UNLOCK_ENTRY) && (next_state!=S_SET_ENTRY && next_state!=S_UNLOCK_ENTRY) ) begin
				entry_len <= '0;
				for (int i=0;i<DIGITS;i++) 
					entry_buf[i] <= 4'h0;
			end
		end
		// lock/unlock edges
		if (current_state==S_SET_ENTRY && next_state==S_LOCKED_IDLE) begin
			for (int i=0;i<DIGITS;i++) begin
				pass_set[i] <= entry_buf[i];
			end
			entry_len <= '0;
			locked <= 1'b1;
		end
		if (current_state==S_CHECK) begin
			if (match) 
			locked <= 1'b0;
			entry_len <= '0;
		end
	end
	end

	// Display 
	localparam logic [47:0] OPEN_DISPLAY   = 48'hFC_C0_8C_86_AB_F7; // "_ O P E n _"
	localparam logic [47:0] LOCKED_DISPLAY = 48'hC7_C0_C6_89_86_C0; // "L O C H E D"

	// Right-justify typed digits into 6 positions; blanks elsewhere
	logic [3:0] disp_nib [DIGITS-1:0];
	always_comb begin
	  // default: blanks
		disp_nib[0] = 4'hF;
		disp_nib[1] = 4'hF;
		disp_nib[2] = 4'hF;
		disp_nib[3] = 4'hF;
		disp_nib[4] = 4'hF;
		disp_nib[5] = 4'hF;

		// right-justify via explicit mapping (avoids variable index math)
		unique case (entry_len)
			3'd0: begin
				// all blanks
			end
			3'd1: begin
				disp_nib[5] = entry_buf[0];
			end
			3'd2: begin
				disp_nib[4] = entry_buf[0];
				disp_nib[5] = entry_buf[1];
			end
			3'd3: begin
				disp_nib[3] = entry_buf[0];
				disp_nib[4] = entry_buf[1];
				disp_nib[5] = entry_buf[2];
			end
			3'd4: begin
				disp_nib[2] = entry_buf[0];
				disp_nib[3] = entry_buf[1];
				disp_nib[4] = entry_buf[2];
				disp_nib[5] = entry_buf[3];
			end
			3'd5: begin
				disp_nib[1] = entry_buf[0];
				disp_nib[2] = entry_buf[1];
				disp_nib[3] = entry_buf[2];
				disp_nib[4] = entry_buf[3];
				disp_nib[5] = entry_buf[4];
			end
			3'd6: begin
				disp_nib[0] = entry_buf[0];
				disp_nib[1] = entry_buf[1];
				disp_nib[2] = entry_buf[2];
				disp_nib[3] = entry_buf[3];
				disp_nib[4] = entry_buf[4];
				disp_nib[5] = entry_buf[5];
			end
			default: ; // keep blanks
		endcase
	end

  // Hex encoders for each position
  logic [7:0] seg_digits [DIGITS-1:0];
  hex7seg8 e5(.nib(disp_nib[5]), .seg_n(seg_digits[5]));
  hex7seg8 e4(.nib(disp_nib[4]), .seg_n(seg_digits[4]));
  hex7seg8 e3(.nib(disp_nib[3]), .seg_n(seg_digits[3]));
  hex7seg8 e2(.nib(disp_nib[2]), .seg_n(seg_digits[2]));
  hex7seg8 e1(.nib(disp_nib[1]), .seg_n(seg_digits[1]));
  hex7seg8 e0(.nib(disp_nib[0]), .seg_n(seg_digits[0]));

  wire is_open_idle   = (current_state==S_OPEN_IDLE);
  wire is_locked_idle = (current_state==S_LOCKED_IDLE);
  wire in_entry       = (current_state==S_SET_ENTRY) || (current_state==S_UNLOCK_ENTRY) || (current_state==S_CHECK);

  assign HEX5 =  is_open_idle   ? OPEN_DISPLAY[47:40] :
                 is_locked_idle ? LOCKED_DISPLAY[47:40] :
                                  seg_digits[0];

  assign HEX4 =  is_open_idle   ? OPEN_DISPLAY[39:32] :
                 is_locked_idle ? LOCKED_DISPLAY[39:32] :
                                  seg_digits[1];

  assign HEX3 =  is_open_idle   ? OPEN_DISPLAY[31:24] :
                 is_locked_idle ? LOCKED_DISPLAY[31:24] :
                                  seg_digits[2];

  assign HEX2 =  is_open_idle   ? OPEN_DISPLAY[23:16] :
                 is_locked_idle ? LOCKED_DISPLAY[23:16] :
                                  seg_digits[3];

  assign HEX1 =  is_open_idle   ? OPEN_DISPLAY[15:8]  :
                 is_locked_idle ? LOCKED_DISPLAY[15:8]  :
                                  seg_digits[4];

  assign HEX0 =  is_open_idle   ? OPEN_DISPLAY[7:0]   :
                 is_locked_idle ? LOCKED_DISPLAY[7:0]   :
                                  seg_digits[5];

  // LEDs
  assign LEDR[0]   = ~key_validn; // shows press (validn active-low)
  assign LEDR[4:1] = key_code;
  assign LEDR[9]   = locked;
  assign LEDR[8:5] = 4'b0;

endmodule


// hex -> 7-seg encoder (active-low gfedcba + dp). 4'hF = BLANK for padding.
module hex7seg8(
  input  logic [3:0] nib,
  output logic [7:0] seg_n
);
  always_comb begin
    unique case (nib)
      4'h0: seg_n=8'b11000000;
      4'h1: seg_n=8'b11111001;
      4'h2: seg_n=8'b10100100;
      4'h3: seg_n=8'b10110000;
      4'h4: seg_n=8'b10011001;
      4'h5: seg_n=8'b10010010;
      4'h6: seg_n=8'b10000010;
      4'h7: seg_n=8'b11111000;
      4'h8: seg_n=8'b10000000;
      4'h9: seg_n=8'b10010000;
      4'hA: seg_n=8'b10001000; // A
      4'hB: seg_n=8'b10000011; // b
      4'hC: seg_n=8'b11000110; // C
      4'hD: seg_n=8'b10100001; // d
      4'hE: seg_n=8'b10000110; // E
      4'hF: seg_n=8'b11111111; // BLANK (so left side is empty while typing)
      default: seg_n=8'b11111111;
    endcase
  end
endmodule
