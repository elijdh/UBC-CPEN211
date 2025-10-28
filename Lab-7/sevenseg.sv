module sevenseg(
    input  logic [3:0] nib,
    output logic [7:0] seg_n
);
    always_comb begin
        unique case (nib)
            4'h0: seg_n = 8'b1100_0000;
            4'h1: seg_n = 8'b1111_1001;
            4'h2: seg_n = 8'b1010_0100;
            4'h3: seg_n = 8'b1011_0000;
            4'h4: seg_n = 8'b1001_1001;
            4'h5: seg_n = 8'b1001_0010;
            4'h6: seg_n = 8'b1000_0010;
            4'h7: seg_n = 8'b1111_1000;
            4'h8: seg_n = 8'b1000_0000;
            4'h9: seg_n = 8'b1001_0000;
            4'hA: seg_n = 8'b1000_1000; // A
            4'hB: seg_n = 8'b1000_0011; // b
            4'hC: seg_n = 8'b1100_0110; // C
            4'hD: seg_n = 8'b1010_0001; // d
            4'hE: seg_n = 8'b1000_0110; // E
            4'hF: seg_n = 8'b1000_1110; // F
            default: seg_n = 8'b1111_1111; // all off
        endcase
    end
endmodule
