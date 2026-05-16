`timescale 1ns/1ps

module tb_pipelined_wallace_multiplier;

    // ---- Testbench parameters ----

    localparam CLK_PERIOD     = 10;
   
    localparam PIPELINE_DEPTH = 5;   
    localparam NUM_RANDOM     = 500; // number of random tests

    // ---- DUT ports ----
    
    reg         clk;
    reg         rst;
    reg  [15:0] a;
    reg  [15:0] b;
    wire [31:0] product;

    // ---- Instantiate DUT ----
    pipelined_wallace_multiplier dut (
        .clk(clk),
        .rst(rst),
        .a(a),
        .b(b),
        .product(product)
    );

    // ---- Clock ----
    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;


    initial begin
        $dumpfile("tb_pipelined_wallace_multiplier.vcd");
        $dumpvars(0, tb_pipelined_wallace_multiplier);
    end

    // ---- Expected shift register to model latency ----
    reg [31:0] expected_shift [0:PIPELINE_DEPTH-1];

    // ---- Counters / stats (module-scope declarations for Verilog-2001) ----
    
    integer i, j;
    integer cycle_count;
    integer errors;
    integer mismatches;
    integer tests;

    // ---- Initialization ----
    
    initial begin
        // init signals
        rst = 1'b1;
        a   = 16'h0000;
        b   = 16'h0000;
        cycle_count = 0;
        errors = 0;
        mismatches = 0;
        tests = 0;

        // clear expected_shift
        for (i = 0; i < PIPELINE_DEPTH; i = i + 1)
            expected_shift[i] = 32'hDEAD_BEEF;

        // hold reset for a few cycles
        repeat (5) @(posedge clk);
        rst = 1'b0;
        @(posedge clk);

        $display("Starting testbench at time %0t (PIPELINE_DEPTH=%0d)", $time, PIPELINE_DEPTH);

      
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
        $display("TESTS DONE: applied %0d vectors, mismatches=%0d, errors=%0d", tests, mismatches, errors);
        if (mismatches == 0) $display("ALL TESTS PASSED.");
        $finish;
    end

    task apply_vector(input [15:0] ai, input [15:0] bi);
    begin
        a = ai;
        b = bi;
        tests = tests + 1;
        @(posedge clk); // hold inputs for one rising edge
    end
    endtask

    always @(posedge clk) begin
        
        // ONLY run the checker logic when NOT in reset
        if (!rst) begin
            // shift expected pipeline: push newest expected at position 0
            // (a and b are the values from the *previous* cycle, 
            // but since we apply new ones in the 'initial' block on posedge,
            // this samples them *before* they change, which is correct)
            expected_shift[0] <= a * b;
            for (i = 1; i < PIPELINE_DEPTH; i = i + 1)
                expected_shift[i] <= expected_shift[i-1];
        
            cycle_count = cycle_count + 1;
        
            // start comparing after PIPELINE_DEPTH cycles
            // This check is now synced to the first *real* vector
            if (cycle_count >= PIPELINE_DEPTH) begin
                if (product !== expected_shift[PIPELINE_DEPTH-1]) begin
                    // Note: We don't print 'a' and 'b' here, as they are the *current*
                    // inputs, not the ones that caused the mismatch.
                    $display("MISMATCH @%0t: expected=0x%08h got=0x%08h",
                             $time, expected_shift[PIPELINE_DEPTH-1], product);
                    mismatches = mismatches + 1;
                end
                 
                 else begin
                    $display("MATCH @%0t: expected=0x%08h got=0x%08h",
                             $time, expected_shift[PIPELINE_DEPTH-1], product);
                 end
            end
        end 
        
        else begin
            cycle_count <= 0;
            for (i = 0; i < PIPELINE_DEPTH; i = i + 1)
                expected_shift[i] <= 32'hDEAD_BEEF;
        end
    end

endmodule