`timescale 1ns / 1ps

// array_multiplier.v
// 16-bit array-style multiplier 

module array_multiplier (
    input  wire [15:0] a,
    input  wire [15:0] b,
    output wire [31:0] p
);
    // create 16 partial products 
    wire [31:0] partial [15:0];
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : gen_partial
            wire [15:0] masked;
            assign masked = a & {16{b[i]}};
            assign partial[i] = {16'b0, masked} << i;
        end
    endgenerate

    // small function to add 32-bit values
    function [31:0] add32;
        input [31:0] x;
        input [31:0] y;
        begin
            add32 = x + y;
        end
    endfunction

    // combine partials in a balanced tree
    wire [31:0] sum_l1 [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : lvl1
            assign sum_l1[i] = add32(partial[2*i], partial[2*i+1]);
        end
    endgenerate

    wire [31:0] sum_l2 [3:0];
    generate
        for (i = 0; i < 4; i = i + 1) begin : lvl2
            assign sum_l2[i] = add32(sum_l1[2*i], sum_l1[2*i+1]);
        end
    endgenerate

    wire [31:0] sum_l3 [1:0];
    generate
        for (i = 0; i < 2; i = i + 1) begin : lvl3
            assign sum_l3[i] = add32(sum_l2[2*i], sum_l2[2*i+1]);
        end
    endgenerate

    assign p = add32(sum_l3[0], sum_l3[1]);

endmodule

