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
    constraint wr_data_c {wr_data inside {[0:10]};}
    constraint write_heavy_c {wr_en dist {0 := 10, 1 := 90};}

    // constraints start off (0) / on (1)
    function new();
        wr_data_c.constraint_mode(0);
        write_heavy_c.constraint_mode(0);
    endfunction

    function void display(string tag);
        $display("[%s]: wr_en=%0b wr_data=%h rd_en=%0b | rd_data=%h full=%0b empty=%0b",
            tag, wr_en, wr_data, rd_en, rd_data, full, empty);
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
            tr.display("GEN");
            gen2drv.put(tr);
        end
        -> done;
    endtask

endclass

class driver;

    virtual fifo_if #(.DATA_W(DATA_W)) vif;
    mailbox #(transaction) gen2drv;
    int count;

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
        forever begin
            
        end

    endtask

    task idle();

    endtask

endclass

// class monitor;
// endclass

// class scoreboard;
// endclass

// class environment;
// endclass

module oop_tb;

    mailbox #(transaction) gen2drv;
    generator gen;

    initial begin
        gen2drv = new();
        gen = new(gen2drv, 10);
        gen.run();
        $finish;
    end

endmodule