`timescale 1ns/1ps

module tb_array_multiplier;

    // ---- Testbench parameters ----
    localparam CLK_PERIOD    = 10;
    // For a combinational array multiplier, use PIPELINE_DEPTH = 1
    localparam PIPELINE_DEPTH = 1;
    localparam NUM_RANDOM     = 500;

    // ---- DUT ports ----
    reg         clk;
    reg         rst;
    reg  [15:0] a;
    reg  [15:0] b;
    wire [31:0] product; // connect to array_multiplier.p

    //  DUT (array_multiplier) ----
    array_multiplier dut (
        .a(a),
        .b(b),
        .p(product)
    );

    // ---- Clock ----
    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // ---- Waveform dump ----
    initial begin
        $dumpfile("tb_array_multiplier.vcd");
        $dumpvars(0, tb_array_multiplier);
    end

    reg [31:0] expected_shift [0:PIPELINE_DEPTH-1];
    reg [15:0] a_shift [0:PIPELINE_DEPTH-1];
    reg [15:0] b_shift [0:PIPELINE_DEPTH-1];

    integer i, j;
    integer cycle_count;
    integer mismatches;
    integer tests;

    initial begin
        rst = 1'b1;
        a   = 16'h0000;
        b   = 16'h0000;
        cycle_count = 0;
        mismatches = 0;
        tests = 0;

        for (i = 0; i < PIPELINE_DEPTH; i = i + 1) begin
            expected_shift[i] = 32'hDEAD_BEEF;
            a_shift[i] = 16'hDEAD;
            b_shift[i] = 16'hDEAD;
        end

        // small reset (DUT is combinational, but keep for consistency)
        repeat (2) @(posedge clk);
        rst = 1'b0;
        @(posedge clk);

        $display("Starting testbench at time %0t (PIPELINE_DEPTH=%0d)", $time, PIPELINE_DEPTH);

        // --- Fixed vectors ---
        apply_vector(16'd0, 16'd0);
        apply_vector(16'd1, 16'd0);
        apply_vector(16'd1, 16'd1);
        apply_vector(16'd15, 16'd15);
        apply_vector(16'd1234, 16'd5678);
        apply_vector(16'hFFFF, 16'h0001);
        apply_vector(16'h8000, 16'h0002);
        apply_vector(16'hFFFF, 16'hFFFF);

        for (j = 0; j < NUM_RANDOM; j = j + 1) begin
            a = $urandom_range(0, 65535);
            b = $urandom_range(0, 65535);
            apply_vector(a, b);
        end

        // After all vectors, wait PIPELINE_DEPTH + a few to flush results
        for (i = 0; i < PIPELINE_DEPTH + 5; i = i + 1)
            @(posedge clk);

        // Report
        $display("TESTS DONE: applied %0d vectors, mismatches=%0d", tests, mismatches);
        if (mismatches == 0) $display("ALL TESTS PASSED.");
        $finish;
    end

    task apply_vector(input [15:0] ai, input [15:0] bi);
    begin
        a = ai;
        b = bi;
        tests = tests + 1;
        @(posedge clk); 
    end
    endtask

    always @(posedge clk) begin
        // push newest expected at position 0
        expected_shift[0] <= a * b;
        a_shift[0] <= a;
        b_shift[0] <= b;

        for (i = 1; i < PIPELINE_DEPTH; i = i + 1) begin
            expected_shift[i] <= expected_shift[i-1];
            a_shift[i] <= a_shift[i-1];
            b_shift[i] <= b_shift[i-1];
        end

        cycle_count = cycle_count + 1;

        if (cycle_count >= PIPELINE_DEPTH) begin
            if (product !== expected_shift[PIPELINE_DEPTH-1]) begin
                $display("MISMATCH @%0t: a=0x%04h b=0x%04h expected=0x%08h got=0x%08h",
                         $time, a_shift[PIPELINE_DEPTH-1], b_shift[PIPELINE_DEPTH-1],
                         expected_shift[PIPELINE_DEPTH-1], product);
                mismatches = mismatches + 1;
            end
            else begin
                $display("PASS     @%0t: a=0x%04h b=0x%04h product=0x%08h",
                         $time, a_shift[PIPELINE_DEPTH-1], b_shift[PIPELINE_DEPTH-1],
                         product);
            end
        end
    end

endmodule
