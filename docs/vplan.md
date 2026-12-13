# Sync FIFO Verification Plan

## Spec

| # | Rule |
|---|---|
| S1 | rst_n low (async) clears the pointers and rd_data. Memory is not cleared, but old data can't be read since the FIFO is empty after reset |
| S2 | After reset: empty = 1, full = 0 |
| S3 | Write goes through when wr_en = 1 and not full |
| S4 | Read goes through when rd_en = 1 and not empty |
| S5 | rd_data is valid the cycle after a read |
| S6 | rd_data holds when there's no read |
| S7 | Write when full is dropped |
| S8 | Read when empty is ignored |
| S9 | Read + write when full: read goes through, write is dropped. When empty: write goes through, read is ignored |
| S10 | Data comes out in the order it went in |
| S11 | DEPTH must be a power of 2 and at least 2 (DEPTH = 1 breaks elaboration) |

## Tests

| Test | What it checks | Spec |
|---|---|---|
| smoke | 1 write, 1 read, same data back | S3-S5 |
| reset | empty, full and rd_data right after reset | S1, S2 |
| fill_drain | fill to full, drain to empty, data in order | S3, S4, S10 |
| overflow | keep writing while full | S7 |
| underflow | keep reading while empty | S6, S8 |
| simul_rw | read + write in the same cycle when half full, empty and full | S9 |
| wrap | enough traffic for both pointers to wrap around | S10 |
| random | random reads and writes over many seeds. wr_data also changes when wr_en = 0 | all |
| reset_mid | reset in the middle of traffic | S1, S2 |
