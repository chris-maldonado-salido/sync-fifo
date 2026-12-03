// -----------------------------------------------------------------------------
// sync_fifo: parameterized synchronous FIFO
//
// Single-clock FIFO with a registered read port. Full and empty are derived
// from read/write pointers that carry one extra "lap" bit.
//
// Parameters:
//   DATA_W  width of each entry in bits
//   DEPTH   number of entries; must be a power of 2 (checked at elaboration)
//
// Clock/reset:
//   clk     single clock for both ports
//   rst_n   asynchronous active-low reset; pointers and rd_data clear to 0
//
// Behavior:
//   - A write is accepted when wr_en = 1 and full = 0; otherwise it is ignored.
//   - A read is accepted when rd_en = 1 and empty = 0; rd_data updates on the
//     same clock edge and is valid the following cycle.
//   - A read and a write in the same cycle are both accepted if each is allowed.
//   - Writes while full and reads while empty are dropped silently (no error flag).
// -------------------------------------------------------------------------------
`timescale 1ns/1ps
module sync_fifo #(
    parameter int DATA_W = 8,
    parameter int DEPTH  = 8
) (
    input  logic              clk,
    input  logic              rst_n,    // active-low reset
    input  logic              wr_en,
    input  logic [DATA_W-1:0] wr_data,
    output logic              full,
    input  logic              rd_en,
    output logic [DATA_W-1:0] rd_data,
    output logic              empty
);

    // Address width: 3 bits when DEPTH = 8
    localparam int AW = $clog2(DEPTH);

    // Elaboration check: wraparound only works for power-of-2 depths
    if (DEPTH != (1 << AW)) begin : g_depth_check
        $error("sync_fifo: DEPTH (%0d) must be a power of 2", DEPTH);
    end

    // Storage
    logic [DATA_W-1:0] mem [DEPTH];

    // Pointers are AW+1 bits: the top bit is the lap bit for full/empty
    // (alternative: a count register, e.g. empty = (count == 0))
    logic [AW:0] wptr, rptr;

    // Address = pointer without the lap bit
    logic [AW-1:0] waddr, raddr;
    assign waddr = wptr[AW-1:0];
    assign raddr = rptr[AW-1:0];

    // Does a write / read actually happen this cycle?
    logic wr_ok, rd_ok;
    assign wr_ok = wr_en && !full;
    assign rd_ok = rd_en && !empty;

    // Write logic (no reset needed)
    always_ff @(posedge clk) begin
        if (wr_ok) mem[waddr] <= wr_data;
    end

    // Read logic (reset so rd_data starts at 0 instead of X)
    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n)     rd_data <= '0;
        else if (rd_ok) rd_data <= mem[raddr];
    end

    // Pointer logic
    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            wptr <= '0;
            rptr <= '0;
        end else begin
            if (wr_ok) wptr <= wptr + 1'b1;
            if (rd_ok) rptr <= rptr + 1'b1;
        end
    end

    // Flag logic
    assign empty = (wptr == rptr);                              // same slot, same lap
    assign full  = (waddr == raddr) && (wptr[AW] != rptr[AW]);  // same slot, writer a lap ahead

endmodule
