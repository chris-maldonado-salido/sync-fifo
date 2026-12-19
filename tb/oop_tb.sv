`timescale 1ns/1ps

package fifo_cfg_pkg;
    localparam int DATA_W = 8;
    localparam int DEPTH = 8;
endpackage

import fifo_cfg_pkg::*;

class transaction;

    // Stimulus
    rand bit wr_en;
    rand bit rd_en;
    rand bit [DATA_W-1:0] wr_data;

    // Observed
    logic [DATA_W-1:0] rd_data;
    logic full;
    logic empty;

    // Constraints
    constraint write_heavy_c {wr_en dist {0 := 10, 1 := 90};}

    // constraints off (0) / on (1)
    function new();
        write_heavy_c.constraint_mode(1);
    endfunction

    function void display(string tag);
        $display("%7t [%s]: wr_en=%0b wr_data=%h rd_en=%0b | rd_data=%h full=%0b empty=%0b",
            $time, tag, wr_en, wr_data, rd_en, rd_data, full, empty);
    endfunction

    function void display_in(string tag);
         $display("%7t [%s]: wr_en=%0b wr_data=%h rd_en=%0b",
            $time, tag, wr_en, wr_data, rd_en);
    endfunction

    function transaction copy();
        copy = new();
        copy.wr_en = this.wr_en;
        copy.rd_en = this.rd_en;
        copy.wr_data = this.wr_data;
        copy.rd_data = this.rd_data;
        copy.full = this.full;
        copy.empty = this.empty;
    endfunction

endclass

class generator;

    mailbox #(transaction) gen2drv;
    int num_items;
    event done;

    function new(mailbox #(transaction) mbx, int n);
        gen2drv = mbx;
        num_items = n;
    endfunction

    task run();
        transaction tr;
        repeat(num_items) begin
            tr = new();
            if (!tr.randomize()) begin
                $fatal(1, "[GEN]: Randomization failed at time %0t", $time);
            end
            // tr.display("GEN");
            gen2drv.put(tr);
        end
        -> done;
    endtask

endclass

class driver;

    virtual fifo_if #(.DATA_W(DATA_W)) vif;
    mailbox #(transaction) gen2drv;
    int count; // use this to later compare to num_items

    function new(virtual fifo_if #(.DATA_W(DATA_W)) vif, mailbox #(transaction) mbx);
        this.vif = vif;
        gen2drv = mbx;
    endfunction

    task reset();
        vif.rst_n <= 0;
        vif.rd_en <= 0;
        vif.wr_en <= 0;
        vif.wr_data <= '0;
        repeat(2) @(negedge vif.clk);
        vif.rst_n <= 1;
        @(negedge vif.clk);
    endtask

    task run();
        transaction tr;
        forever begin
            gen2drv.get(tr);
            @(negedge vif.clk);
            vif.wr_en <= tr.wr_en;
            vif.rd_en <= tr.rd_en;
            vif.wr_data <= tr.wr_data;
            tr.display_in("DRV");
            count++;
        end
    endtask

    task idle();
        @(negedge vif.clk);
        vif.wr_en <= 0;
        vif.rd_en <= 0;
    endtask

endclass

class monitor;

    virtual fifo_if #(.DATA_W(DATA_W)) vif;
    mailbox #(transaction) mon2sco;

    function new(virtual fifo_if #(.DATA_W(DATA_W)) vif, mailbox #(transaction) mbx);
        this.vif = vif;
        mon2sco = mbx;
    endfunction

    task run();
        transaction tr;
        forever begin
            @(posedge vif.clk);
            #1; // sample after DUT outputs settle; inputs don't change until negedge
                // (sampling right at the posedge races with the DUT's updates)
            tr = new();
            tr.wr_en = vif.wr_en;
            tr.rd_en = vif.rd_en;
            tr.wr_data = vif.wr_data;
            tr.rd_data = vif.rd_data;
            tr.full = vif.full;
            tr.empty = vif.empty;
            // tr.display("MON");
            mon2sco.put(tr);
        end
    endtask

endclass

class scoreboard;

    mailbox #(transaction) mon2sco;
    int num_items;
    int num_writes;
    int num_reads;
    int num_errors;
    bit [DATA_W-1:0] q[$]; // used to model the FIFO (keep unbounded as in no depth)

    function new(mailbox #(transaction) mbx);
        mon2sco = mbx;
    endfunction

    task run();
        transaction tr;
        bit wr_ok, rd_ok, exp_empty, exp_full;
        logic [DATA_W-1:0] exp_rd;
        forever begin
            mon2sco.get(tr);
            tr.display("SCO");

            // The model has to apply the same operations before we compare, 
            // or every flag check would be one cycle behind

            wr_ok = tr.wr_en && (q.size() < DEPTH);
            rd_ok = tr.rd_en && (q.size() > 0); 

            // Write model
            if(wr_ok) begin
                q.push_back(tr.wr_data);
                num_writes++;
            end

            // Read model and check
            if(rd_ok) begin 
                exp_rd = q.pop_front();
                if (tr.rd_data !== exp_rd) begin
                    $display("[SCO] ERROR @ %t: rd_data = %h | expected %h", $time, tr.rd_data, exp_rd);
                    num_errors++;
                end
                num_reads++;
            end

            // Flag checks 
            exp_empty = (q.size() == 0);
            exp_full = (q.size() == DEPTH);

            if (tr.empty !== exp_empty || tr.full !== exp_full) begin
                $display("[SCO]: ERROR @ %t empty = %0b, full = %0b, expected empty = %0b, full = %0b (model size %0d)",
                        $time, tr.empty, tr.full, exp_empty, exp_full, q.size());
                num_errors++;
            end
            num_items++;
        end
    endtask

    function void report();
    $display("---------------- SUMMARY ----------------");
    $display("Items  : %0d", num_items);
    $display("Writes : %0d", num_writes);
    $display("Reads  : %0d", num_reads);
    $display("Errors : %0d", num_errors);
    $display("RESULT : %s", (num_errors == 0) ? "PASS" : "FAIL");
    endfunction

endclass

class environment;
    virtual fifo_if #(.DATA_W(DATA_W)) vif;
    mailbox #(transaction) gen2drv;
    mailbox #(transaction) mon2sco;
    generator gen;
    driver drv;
    monitor mon;
    scoreboard sco;

    function new(virtual fifo_if #(.DATA_W(DATA_W)) vif, int n);
        this.vif = vif;
        gen2drv = new();
        mon2sco = new();
        gen = new(gen2drv, n);
        drv = new(vif, gen2drv);
        mon = new(vif, mon2sco);
        sco = new(mon2sco);
    endfunction

    task run();
        drv.reset();
        fork
            gen.run();
            drv.run();
            mon.run();
            sco.run();
        join_none // no process needs to finish to break out
        wait(gen.num_items == drv.count); // blocks until condition met
        drv.idle();
        repeat (2) @(posedge vif.clk);
        sco.report();
    endtask

endclass

module oop_tb;

    environment env;
    int num_items = 100;

    logic clk; initial clk = 0 ;
    always #5 clk = ~clk;

    fifo_if #(.DATA_W(DATA_W)) dut_if (clk); 
    sync_fifo #(.DATA_W(DATA_W), .DEPTH(DEPTH)) dut (
        .clk    (dut_if.clk),
        .rst_n  (dut_if.rst_n),
        .wr_en  (dut_if.wr_en),
        .wr_data(dut_if.wr_data),
        .full   (dut_if.full),
        .rd_en  (dut_if.rd_en),
        .rd_data(dut_if.rd_data),
        .empty  (dut_if.empty)
    );

    initial begin
        $timeformat(-9, 0, " ns", 8);
        env = new(dut_if, num_items);
        env.run();
        $finish;
    end

    initial begin 
        $dumpfile("dump.vcd");
        $dumpvars(0, oop_tb);
    end

endmodule