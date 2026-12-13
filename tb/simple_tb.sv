// Simple testbench that verifies the basic functionality of our FIFO.
// Tested reset, empty flag, read after write
// Learned this is called a "smoke test"

`timescale 1ns/1ps

module simple_tb;
    
    // Width and depth in one place
    localparam int W = 8;
    localparam int D = 8;
    
    // Instantiate the DUT
    // logic       rst_n, wr_en, full, rd_en, empty;
    // logic [W-1:0] wr_data, rd_data;
    // sync_fifo #(.DATA_W(W), .DEPTH(D)) dut (.*);

    fifo_if #(.DATA_W(W)) vif(clk); // other way with the interface for our UVM tb
    sync_fifo #(.DATA_W(W), .DEPTH(D)) dut (
        .clk    (vif.clk),
        .rst_n  (vif.rst_n),
        .wr_en  (vif.wr_en),
        .wr_data(vif.wr_data),
        .full   (vif.full),
        .rd_en  (vif.rd_en),
        .rd_data(vif.rd_data),
        .empty  (vif.empty)
    );

    // Clock generation
    logic clk = 0;
    always #5 clk = ~clk;

    initial begin

        $dumpfile("dump.vcd");
        $dumpvars(0, simple_tb);

        // Reset
        vif.rst_n   = 0;
        vif.wr_en   = 0;
        vif.rd_en   = 0;
        vif.wr_data = '0;
        repeat (2) @(negedge clk);
        vif.rst_n = 1;

        // Check if empty after reset
        @(negedge clk);
        if (!vif.empty) $display("FAIL: not empty after reset");
        
        // Write one value
        vif.wr_en   = 1;
        vif.wr_data = 8'hA5;
        @(negedge clk);
        vif.wr_en = 0;
        if (vif.empty) $display("FAIL: still empty after a write");

        // Read it back
        vif.rd_en = 1;
        @(negedge clk);
        vif.rd_en = 0;

        // Check: the data came back and the FIFO is empty again
        if (vif.rd_data === 8'hA5 && vif.empty)
            $display("PASS: read back %h, FIFO empty again", vif.rd_data);
        else
            $display("FAIL: rd_data=%h (expected a5), empty=%b", vif.rd_data, vif.empty);

        $finish;
    end

endmodule
