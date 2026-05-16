module fulladder (input wire a,b,c, output wire s,output wire cout);
    assign s=a^b^c;
    assign cout=(a&b)|(b&c)|(a&c);
endmodule

module compressor7to3 (input wire x0,x1,x2,x3,x4,x5,x6,output wire S,C,C2);
    wire s01, c01;
    wire s23, c23;
    fulladder u01 (.a(x0),.b(x1),.c(x2),.s(s01),.cout(c01));
    fulladder u23 (.a(x3),.b(x4),.c(x5),.s(s23),.cout(c23));
    wire s2,c2;
    fulladder u2 (.a(s01),.b(s23),.c(x6),.s(s2),.cout(c2));
    wire s3,c3;
    fulladder u3 (.a(c01),.b(c23),.c(c2),.s(s3),.cout(c3));

    assign S=s2;   
    assign C=s3;   
    assign C2=c3;   
endmodule

module compressor7to3array (
    input  wire [31:0] x0, x1, x2, x3, x4, x5, x6,
    output wire [31:0] S, C, C2
);
    genvar i;
    wire [31:0] C_temp, C2_temp;
    generate
        for (i=0;i<32;i=i+1) begin
            compressor7to3 u (
                .x0(x0[i]), .x1(x1[i]), .x2(x2[i]), .x3(x3[i]),
                .x4(x4[i]), .x5(x5[i]), .x6(x6[i]),
                .S(S[i]), .C(C_temp[i]), .C2(C2_temp[i])
            );
        end
    endgenerate
    assign C  = C_temp << 1;
    assign C2 = C2_temp << 2;
endmodule

module compressor3to2array (
    input wire [31:0] x,
    input wire [31:0] y,
    input wire [31:0] z,
    output wire [31:0] ss,
    output wire [31:0] cout
);
    assign ss=x^y^z;
    assign cout=((x & y)|(x&z)|(y&z))<<1;
endmodule

module compressor4to2array(
    input wire[31:0] x0,x1,x2,x3,
    output wire[31:0] S,C
);
    wire [31:0] s1, c1;
    compressor3to2array C3_1 (.x(x0),.y(x1),.z(x2),.ss(s1),.cout(c1));
    compressor3to2array C3_2 (.x(x3),.y(s1),.z(c1),.ss(S),.cout(C));
endmodule

module cla32 (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire cin,
    output wire [31:0] sum,
    output wire cout
);
    wire [31:0] p, g;  
    wire [32:0] c;

    assign p = a ^ b;
    assign g = a & b;

    assign c[0] = cin;

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : carry_chain
            assign c[i+1] = g[i] | (p[i] & c[i]);
        end
    endgenerate

    assign sum  = p ^ c[31:0];
    assign cout = c[32];
endmodule

module pipelined_wallace_multiplier (
    input  wire clk,
    input  wire rst,
    input  wire [15:0] a,
    input  wire [15:0] b,
    output reg  [31:0] product
);

    // Stage 1: Partial Products + 2x 7:3 Compressors
    
    wire [31:0] pp [0:15];
    genvar r, k;
    generate
        for (r=0; r<16; r=r+1) begin : row
            for (k=0; k<32; k=k+1) begin : col
                if ((k >= r) && (k < r + 16))
                    assign pp[r][k] = a[k - r] & b[r];
                else
                    assign pp[r][k] = 1'b0;
            end
        end
    endgenerate

    wire [31:0] s0, c0, c02;
    wire [31:0] s1, c1, c12;

    compressor7to3array G0 (.x0(pp[0]),.x1(pp[1]),.x2(pp[2]),
                            .x3(pp[3]),.x4(pp[4]),.x5(pp[5]),.x6(pp[6]),
                            .S(s0),.C(c0),.C2(c02));

    compressor7to3array G1 (.x0(pp[7]),.x1(pp[8]),.x2(pp[9]),
                            .x3(pp[10]),.x4(pp[11]),.x5(pp[12]),.x6(pp[13]),
                            .S(s1),.C(c1),.C2(c12));

    
    reg [31:0] s0_r, s1_r, c0_r, c1_r, c02_r, c12_r, pp14_r, pp15_r;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            s0_r <= 0; s1_r <= 0; c0_r <= 0; c1_r <= 0;
            c02_r <= 0; c12_r <= 0; pp14_r <= 0; pp15_r <= 0;
        end else begin
            s0_r <= s0; s1_r <= s1; c0_r <= c0; c1_r <= c1;
            c02_r <= c02; c12_r <= c12; pp14_r <= pp[14]; pp15_r <= pp[15];
        end
    end

    // Stage 2: 7:3 Compression on 7 inputs -> 4 outputs

    wire [31:0] sA, cA, cA2;
    compressor7to3array G2 (.x0(s0_r),.x1(s1_r),.x2(c0_r),
                            .x3(c1_r),.x4(c02_r),.x5(c12_r),.x6(pp14_r),
                            .S(sA),.C(cA),.C2(cA2));

    reg [31:0] sA_r, cA_r, cA2_r, last_r;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sA_r <= 0; cA_r <= 0; cA2_r <= 0; last_r <= 0;
        end else begin
            sA_r <= sA; cA_r <= cA; cA2_r <= cA2; last_r <= pp15_r;
        end
    end

    // Stage 3: 4:2 Compressor
    
    wire [31:0] sum, carry;
    compressor4to2array C4_2 (.x0(sA_r), .x1(cA_r), .x2(cA2_r), .x3(last_r),
                              .S(sum), .C(carry));

    reg [31:0] sum_r, carry_r;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sum_r <= 0; carry_r <= 0;
        end else begin
            sum_r <= sum; carry_r <= carry;
        end
    end

    // Stage 4: CLA Addition
    
    wire [31:0] sum_final;
    wire cout_final;
    cla32 FINAL_ADDER (
        .a(sum_r),
        .b(carry_r),
        .cin(1'b0),
        .sum(sum_final),
        .cout(cout_final)
    );

    always @(posedge clk or posedge rst) begin
        if (rst)
            product <= 0;
        else
            product <= sum_final;
    end

endmodule
