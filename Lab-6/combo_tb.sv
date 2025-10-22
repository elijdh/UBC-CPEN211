`timescale 1ns/1ps

module combo_tb;
  // DUT ports
  logic        MAX10_CLK1_50;
  logic [1:0]  KEY;
  wire  [15:0] ARDUINO_IO;
  wire  [7:0]  HEX5,HEX4,HEX3,HEX2,HEX1,HEX0;
  wire  [9:0]  LEDR;

  // "keyboard" drivers (tb side) -> drive the bus pins the DUT reads
  logic        key_validn_tb;
  logic [3:0]  key_code_tb;

  // Drive only the pins we use; leave others Z
  assign ARDUINO_IO[12]   = key_validn_tb;
  assign ARDUINO_IO[11:8] = key_code_tb;
  assign ARDUINO_IO[7:0]  = 'z;
  assign ARDUINO_IO[15:13]= 'z;

  // Clock: 50 MHz
  initial MAX10_CLK1_50 = 0;
  always  #10 MAX10_CLK1_50 = ~MAX10_CLK1_50; // 20 ns period

  // Reset
  initial begin
    KEY = 2'b00;          // KEY[0]=0 = reset asserted
    key_validn_tb = 1'b1; // idle high
    key_code_tb   = 4'h0;
    repeat (10) @(posedge MAX10_CLK1_50);
    KEY[0] = 1'b1;        // release reset
  end

  // Device under test
  combo dut (
    .MAX10_CLK1_50(MAX10_CLK1_50),
    .KEY(KEY),
    .ARDUINO_IO(ARDUINO_IO),
    .HEX5(HEX5), .HEX4(HEX4), .HEX3(HEX3),
    .HEX2(HEX2), .HEX1(HEX1), .HEX0(HEX0),
    .LEDR(LEDR)
  );

  // Keyboard press helper
  // Drives one key with the lab protocol: validn low while code is stable.
  task automatic press(input [3:0] code);
    begin
      // setup code while validn still high
      key_code_tb   = code;
      @(posedge MAX10_CLK1_50);

      // assert validn low for several cycles (>=3 cyc per lab)
      key_validn_tb = 1'b0;
      repeat (6) @(posedge MAX10_CLK1_50);

      // deassert validn; release
      key_validn_tb = 1'b1;
      // small gap between keys
      repeat (6) @(posedge MAX10_CLK1_50);
    end
  endtask

  // Codes: 0..9,A..D, E=#, F=*
  localparam [3:0] K0=4'h0,K1=4'h1,K2=4'h2,K3=4'h3,K4=4'h4,K5=4'h5,K6=4'h6,K7=4'h7,K8=4'h8,K9=4'h9;
  localparam [3:0] KA=4'hA,KB=4'hB,KC=4'hC,KD=4'hD, KHASH=4'hE, KSTAR=4'hF;

  // Test sequence
  initial begin
    // Wait out of reset
    repeat (20) @(posedge MAX10_CLK1_50);

    // 1) Lock with code 1 2 3 4 5 6 #
    press(K1); press(K2); press(K3); press(K4); press(K5); press(K6); press(KHASH);
    // Expect: LEDR[9]=1, HEX shows LOCHED

    // 2) Try wrong unlock 1 1 1 1 1 1 #
    press(K1); press(K1); press(K1); press(K1); press(K1); press(K1); press(KHASH);
    // Expect: still locked

    // 3) Clear with * then enter correct 1 2 3 4 5 6 #
    press(KSTAR); // clear entry
    press(K1); press(K2); press(K3); press(K4); press(K5); press(K6); press(KHASH);
    // Expect: unlock, LEDR[9]=0, HEX shows _OPEn_

    // 4) Relock with new code A B C D 9 0 #
    press(KA); press(KB); press(KC); press(KD); press(K9); press(K0); press(KHASH);

    // 5) Unlock with the same A B C D 9 0 #
    press(KA); press(KB); press(KC); press(KD); press(K9); press(K0); press(KHASH);

    // Done
    repeat (50) @(posedge MAX10_CLK1_50);
    $finish;
  end
endmodule
