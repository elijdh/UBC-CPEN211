module sevenseg_tb;
  logic [3:0] data;
  logic [6:0] segments;
  logic [6:0] segments_expected;
  logic clk, reset;
  int unsigned vectornum, errors;
  logic [11:0] testvectors [0:1023]; // {exp[6:0], data[3:0]}

  sevenseg dut(.data(data), .segments(segments));

  // clock gen
  always begin
    clk = 1; #5;
    clk = 0; #5;
  end

  initial begin
    $readmemh("sevenseg.tv", testvectors);
    vectornum = 0; errors = 0;
    reset = 1; #22; reset = 0;
  end

  // On each posedge, check previous vector and apply the next
  always @(posedge clk) if (!reset) begin
    if (testvectors[vectornum] === 12'hxxx) begin
      $display("%0d tests completed with %0d errors", vectornum, errors);
      $stop;
    end

    // check result from previous cycle
    if (vectornum > 0) begin
      if (segments !== segments_expected) begin
        $display("ERROR @vec %0d: data=%h got=%b exp=%b",
                 vectornum-1, data, segments, segments_expected);
        errors++;
      end
    end

    // apply next test vector
    {segments_expected, data} = testvectors[vectornum];
    vectornum++;
  end
endmodule
