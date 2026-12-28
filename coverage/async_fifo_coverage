
`timescale 1ns/1ps

module async_fifo_coverage #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 4,
    parameter int DEPTH      = 16,
    parameter int PTR_WIDTH  = ADDR_WIDTH + 1
)(
    input logic wr_clk,
    input logic rd_clk,

    input logic arst_n,
    input logic wr_rst_n,
    input logic rd_rst_n,

    input logic wr_en,
    input logic rd_en,

    input logic full,
    input logic empty,

    input logic write_accept,
    input logic read_accept,

    input logic [PTR_WIDTH-1:0] wr_bin,
    input logic [PTR_WIDTH-1:0] rd_bin
);

    // Activity encoding:
    // 00 = No accepted transaction
    // 10 = Write only
    // 01 = Read only
    // 11 = Read and write accepted
    logic [1:0] activity;

    assign activity = {write_accept, read_accept};

    // Detect pointer wraparound on accepted transactions
    logic wr_wrap;
    logic rd_wrap;

    assign wr_wrap = write_accept &&
                     (wr_bin[ADDR_WIDTH-1:0] == DEPTH-1);

    assign rd_wrap = read_accept &&
                     (rd_bin[ADDR_WIDTH-1:0] == DEPTH-1);


    // ==================================================
    // WRITE DOMAIN COVERAGE
    // ==================================================

    covergroup wr_cg @(posedge wr_clk);

        option.per_instance = 1;

        cp_reset:
            coverpoint arst_n {
                bins reset_active  = {0};
                bins reset_released = {1};
            }

        cp_full:
            coverpoint full iff (wr_rst_n) {
                bins not_full  = {0};
                bins full_state = {1};
            }

        cp_write:
            coverpoint wr_en iff (wr_rst_n) {
                bins write_disabled  = {0};
                bins write_requested = {1};
            }

        cp_write_accept:
            coverpoint write_accept iff (wr_rst_n) {
                bins rejected = {0};
                bins accepted = {1};
            }

        cp_blocked_write:
            coverpoint (wr_en && full) iff (wr_rst_n) {
                bins blocked_write = {1};
            }

        cp_wr_wrap:
            coverpoint wr_wrap iff (wr_rst_n) {
                bins pointer_wraparound = {1};
            }

        // Cross 1: Write request versus FIFO full status
        cp_write_full_cross:
            cross cp_write, cp_full;

        // Cross 2: Accepted write versus FIFO full status
        cp_write_accept_full_cross:
            cross cp_write_accept, cp_full {
                ignore_bins accepted_while_full =
                    binsof(cp_write_accept.accepted) &&
                    binsof(cp_full.full_state);
            }

        cp_activity:
            coverpoint activity iff (wr_rst_n && rd_rst_n) {
                bins idle       = {2'b00};
                bins write_only = {2'b10};
                bins read_only  = {2'b01};
                bins both       = {2'b11};
            }

    endgroup


    // ==================================================
    // READ DOMAIN COVERAGE
    // ==================================================

    covergroup rd_cg @(posedge rd_clk);

        option.per_instance = 1;

        cp_reset:
            coverpoint arst_n {
                bins reset_active   = {0};
                bins reset_released = {1};
            }

        cp_empty:
            coverpoint empty iff (rd_rst_n) {
                bins not_empty   = {0};
                bins empty_state = {1};
            }

        cp_read:
            coverpoint rd_en iff (rd_rst_n) {
                bins read_disabled  = {0};
                bins read_requested = {1};
            }

        cp_read_accept:
            coverpoint read_accept iff (rd_rst_n) {
                bins rejected = {0};
                bins accepted = {1};
            }

        cp_blocked_read:
            coverpoint (rd_en && empty) iff (rd_rst_n) {
                bins blocked_read = {1};
            }

        cp_rd_wrap:
            coverpoint rd_wrap iff (rd_rst_n) {
                bins pointer_wraparound = {1};
            }

        // Cross 1: Read request versus FIFO empty status
        cp_read_empty_cross:
            cross cp_read, cp_empty;

        // Cross 2: Accepted read versus FIFO empty status
        cp_read_accept_empty_cross:
            cross cp_read_accept, cp_empty {
                ignore_bins accepted_while_empty =
                    binsof(cp_read_accept.accepted) &&
                    binsof(cp_empty.empty_state);
            }

    endgroup


    // ==================================================
    // CONSTRUCT COVERAGE GROUPS
    // ==================================================

    wr_cg write_coverage = new();
    rd_cg read_coverage  = new();


    // ==================================================
    // COVERAGE SUMMARY
    // ==================================================

    final begin

        $display("\n==================================");
        $display(" ASYNCHRONOUS FIFO FUNCTIONAL COVERAGE");
        $display("==================================");

        $display("Write coverage : %0.2f%%",
                 write_coverage.get_coverage());

        $display("Read coverage  : %0.2f%%",
                 read_coverage.get_coverage());

        $display("Overall coverage : %0.2f%%",
                 (write_coverage.get_coverage() +
                  read_coverage.get_coverage()) / 2.0);

        $display("==================================");

    end

endmodule

