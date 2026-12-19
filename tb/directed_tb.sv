`timescale 1ns/1ps

// Directed testbench for sync_fifo

module directed_tb;

    localparam int W = 8;
    localparam int D = 8;

    // Clock
    logic clk; initial clk = 0;
    always #5 clk = ~clk; // 1/10ns = 100MHz

    // Interface and DUT (same as simple_tb)
    fifo_if #(.DATA_W(W)) dut_if (clk);
    sync_fifo #(.DATA_W(W), .DEPTH(D)) dut (
        .clk    (dut_if.clk),
        .rst_n  (dut_if.rst_n),
        .wr_en  (dut_if.wr_en),
        .wr_data(dut_if.wr_data),
        .full   (dut_if.full),
        .rd_en  (dut_if.rd_en),
        .rd_data(dut_if.rd_data),
        .empty  (dut_if.empty)
    );

    int errors = 0;

    task automatic do_reset();
        dut_if.rst_n   <= 0;
        dut_if.wr_en   <= 0;
        dut_if.rd_en   <= 0;
        dut_if.wr_data <= '0;
        repeat (2) @(negedge clk);
        dut_if.rst_n <= 1;
        @(negedge clk);
    endtask

    task automatic write(input logic [W-1:0] data);
        dut_if.wr_en   <= 1;
        dut_if.wr_data <= data;
        @(negedge clk);
        dut_if.wr_en   <= 0;
    endtask

    task automatic read(input logic [W-1:0] expected);
        dut_if.rd_en <= 1;
        @(negedge clk);
        dut_if.rd_en <= 0;
        // Check
        if (dut_if.rd_data !== expected) begin
            $display("FAIL: rd_data = %0h | expected = %0h", dut_if.rd_data, expected);
            errors++;
        end
    endtask

    task automatic write_read(input logic [W-1:0] data, input logic [W-1:0] expected);
        dut_if.wr_en   <= 1;
        dut_if.wr_data <= data;
        dut_if.rd_en   <= 1;
        @(negedge clk);
        dut_if.wr_en <= 0;
        dut_if.rd_en <= 0;

        // Check
        if (dut_if.rd_data !== expected) begin
            $display("FAIL: rd_data = %0h | expected = %0h", dut_if.rd_data, expected);
            errors++;
        end
    endtask

    // Same as simple_tb.sv
    task automatic test_smoke();
        $display("--- smoke ---");
        do_reset();
        write(W'(1));
        read(W'(1));
        if (dut_if.empty !== 1) begin
            $display("FAIL smoke: Not empty at the end");
            errors++;
        end
    endtask

    task automatic test_reset();
        $display("--- reset ---");
        do_reset();
        write(W'(1));
        write(W'(2));
        read(W'(1)); // recall expected value is passed
        do_reset();
        // Check: Flags depend on wptr and rptr
        if (dut_if.empty !== 1 || dut_if.full !== 0 || dut_if.rd_data !== '0) begin
            $display("FAIL reset: empty = %0b, full = %0b, rd_data = %0h",
                     dut_if.empty, dut_if.full, dut_if.rd_data);
            errors++;
        end
    endtask

    task automatic test_fill_drain();
        $display("--- fill_drain ---");
        do_reset();

        // Fill
        for (int i = 0; i < D; i++) begin
            write(W'(i + 1));
        end
        if (dut_if.full !== 1) begin
            $display("FAIL fill_drain: FIFO not full after %0d writes", D);
            errors++;
        end

        // Drain (same order as the writes)
        for (int i = 0; i < D; i++) begin
            read(W'(i + 1));
        end
        if (dut_if.empty !== 1 || dut_if.full !== 0) begin
            $display("FAIL fill_drain: after drain empty = %0b, full = %0b", dut_if.empty, dut_if.full);
            errors++;
        end
    endtask

    task automatic test_overflow();
        $display("--- overflow ---");
        do_reset();

        // Fill
        for (int i = 0; i < D; i++) begin
            write(W'(i + 1));
        end

        // 2 writes that should be dropped
        write(W'(D + 1));
        write(W'(D + 2));

        // Drain
        for (int i = 0; i < D; i++) begin
            read(W'(i + 1));
        end

        // Check: if the extra writes moved wptr, the FIFO isn't empty yet
        if (dut_if.empty !== 1) begin
            $display("FAIL overflow: not empty after %0d reads", D);
            errors++;
        end
    endtask

    task automatic test_underflow();
        $display("--- underflow ---");
        do_reset();

        // Leave the FIFO empty with a known rd_data
        write(W'(1));
        read(W'(1));

        // 2 reads that should be ignored
        read(W'(1));
        read(W'(1));

        // Check: Bad read should not have moved rptr
        if (dut_if.empty !== 1) begin
            $display("FAIL underflow: not empty after reads while empty");
            errors++;
        end

        // Still works normally after reading while empty
        write(W'(2));
        read(W'(2));
    endtask

    task automatic test_simul_rw();
        $display("--- simul_rw ---");

        // Half full: both the write and the read go through
        do_reset();
        for (int i = 0; i < D/2; i++) begin
            write(W'(i + 1));
        end
        write_read(W'(D/2 + 1), W'(1)); // write D/2+1 and read oldest (1)
        for (int i = 1; i <= D/2; i++) begin
            read(W'(i + 1)); // 2...D/2+1, in order
        end
        if (dut_if.empty !== 1) begin
            $display("FAIL simul_rw half: not empty after drain");
            errors++;
        end

        // Empty: write goes through, read is ignored
        do_reset();
        write(W'(1));
        read(W'(1)); // empty, rd_data = 1
        write_read(W'(2), W'(1)); // rd_data must stay 1
        if (dut_if.empty !== 0) begin
            $display("FAIL simul_rw empty: write was dropped");
            errors++;
        end
        read(W'(2)); // the write landed
        if (dut_if.empty !== 1) begin
            $display("FAIL simul_rw empty: not empty after drain");
            errors++;
        end

        // Full: read goes through, write is dropped
        do_reset();
        for (int i = 0; i < D; i++) begin
            write(W'(i + 1)); // 1..D
        end
        write_read(W'(D + 1), W'(1)); // read oldest (1), D+1 dropped
        if (dut_if.full !== 0) begin
            $display("FAIL simul_rw full: still full after read");
            errors++;
        end
        for (int i = 1; i < D; i++) begin
            read(W'(i + 1)); // 2..D; D+1 must not appear
        end
        if (dut_if.empty !== 1) begin
            $display("FAIL simul_rw full: not empty after drain");
            errors++;
        end
    endtask

    task automatic test_wrap();
        int wr_val = 1; // next value to write
        int rd_val = 1; // next value expected out

        $display("--- wrap ---");
        do_reset();

        // Shift both pointers to the middle of the memory
        for (int i = 0; i < D/2; i++) begin
            write(W'(wr_val++));
        end
        for (int i = 0; i < D/2; i++) begin
            read(W'(rd_val++));
        end

        // Two rounds of fill/drain: each round wraps the address past D-1,
        // and the second round flips the lap bit back
        for (int round = 0; round < 2; round++) begin
            for (int i = 0; i < D; i++) begin
                write(W'(wr_val++));
            end
            if (dut_if.full !== 1) begin
                $display("FAIL wrap round %0d: not full after %0d writes", round, D);
                errors++;
            end

            for (int i = 0; i < D; i++) begin
                read(W'(rd_val++));
            end
            if (dut_if.empty !== 1) begin
                $display("FAIL wrap round %0d: not empty after %0d reads", round, D);
                errors++;
            end
        end
    endtask

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, directed_tb);

        test_smoke();
        test_reset();
        test_fill_drain();
        test_overflow();
        test_underflow();
        test_simul_rw();
        test_wrap();

        if (errors == 0) $display("PASS: all tests passed");
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end

endmodule
