
`timescale 1ns/1ps

`ifndef FIFO_WR_CLK_PERIOD
    `define FIFO_WR_CLK_PERIOD 10
`endif

`ifndef FIFO_RD_CLK_PERIOD
    `define FIFO_RD_CLK_PERIOD 20
`endif

module tb_async_fifo_clock_variation;

    parameter int DATA_WIDTH = 8;
    parameter int ADDR_WIDTH = 4;
    parameter int DEPTH      = 16;

    localparam int PTR_WIDTH = ADDR_WIDTH + 1;

    localparam time WR_CLK_PERIOD = `FIFO_WR_CLK_PERIOD;
    localparam time RD_CLK_PERIOD = `FIFO_RD_CLK_PERIOD;

    // Clock and reset
    logic wr_clk;
    logic rd_clk;
    logic arst_n;

    // FIFO interface
    logic                  wr_en;
    logic                  rd_en;
    logic [DATA_WIDTH-1:0] wr_data;
    logic [DATA_WIDTH-1:0] rd_data;
    logic                  full;
    logic                  empty;

    // Test control
    bit run_traffic;
    bit drain_enable;

    // Scoreboard
    logic [DATA_WIDTH-1:0] expected_queue[$];
    logic [DATA_WIDTH-1:0] expected_data;

    integer write_count;
    integer read_count;
    integer error_count;
    integer max_queue_size;
    integer full_blocked_count;
    integer empty_blocked_count;

    // ------------------------------------------------
    // DUT
    // ------------------------------------------------

    async_fifo #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH),
        .DEPTH      (DEPTH)
    ) dut (
        .wr_clk  (wr_clk),
        .rd_clk  (rd_clk),
        .arst_n  (arst_n),
        .wr_en   (wr_en),
        .rd_en   (rd_en),
        .wr_data (wr_data),
        .rd_data (rd_data),
        .full    (full),
        .empty   (empty)
    );

    // ------------------------------------------------
    // Gray pointer assertions
    // ------------------------------------------------

    async_fifo_gray_assertions #(
        .PTR_WIDTH(PTR_WIDTH)
    ) gray_sva (
        .wr_clk   (wr_clk),
        .rd_clk   (rd_clk),
        .wr_rst_n (dut.wr_rst_n),
        .rd_rst_n (dut.rd_rst_n),
        .wr_gray  (dut.wr_gray),
        .rd_gray  (dut.rd_gray),
        .wr_en    (wr_en),
        .rd_en    (rd_en),
        .full     (full),
        .empty    (empty)
    );

    // ------------------------------------------------
    // Independent clocks
    // ------------------------------------------------

    initial begin
        wr_clk = 0;
        forever #(WR_CLK_PERIOD/2.0) wr_clk = ~wr_clk;
    end

    initial begin
        rd_clk = 0;
        #1;
        forever #(RD_CLK_PERIOD/2.0) rd_clk = ~rd_clk;
    end

    // ------------------------------------------------
    // Write driver
    // ------------------------------------------------

    always @(negedge wr_clk) begin
        if (!arst_n || !dut.wr_rst_n) begin
            wr_en   <= 0;
            wr_data <= '0;
        end
        else if (run_traffic) begin
            wr_en   <= 1;
            wr_data <= $urandom;
        end
        else begin
            wr_en <= 0;
        end
    end

    // ------------------------------------------------
    // Read driver
    // ------------------------------------------------

    always @(negedge rd_clk) begin
        if (!arst_n || !dut.rd_rst_n)
            rd_en <= 0;
        else if (run_traffic || drain_enable)
            rd_en <= 1;
        else
            rd_en <= 0;
    end

    // ------------------------------------------------
    // Write scoreboard monitor
    // ------------------------------------------------

    always @(posedge wr_clk) begin
        if (arst_n && dut.wr_rst_n) begin

            if (wr_en && !full) begin
                expected_queue.push_back(wr_data);
                write_count++;

                if (expected_queue.size() > max_queue_size)
                    max_queue_size = expected_queue.size();
            end
            else if (wr_en && full) begin
                full_blocked_count++;
            end

        end
    end

    // ------------------------------------------------
    // Read scoreboard monitor
    // ------------------------------------------------

    always @(posedge rd_clk) begin
        if (arst_n && dut.rd_rst_n) begin

            if (rd_en && !empty) begin

                if (expected_queue.size() == 0) begin
                    $error("SCOREBOARD ERROR: Read accepted but queue is empty");
                    error_count++;
                end
                else begin

                    expected_data = expected_queue[0];

                    #1;

                    if (rd_data !== expected_data) begin
                        $error("DATA MISMATCH: Expected=%h Actual=%h",
                               expected_data, rd_data);
                        error_count++;
                    end

                    expected_queue.pop_front();
                    read_count++;
                end

            end
            else if (rd_en && empty) begin
                empty_blocked_count++;
            end

        end
    end

    // ------------------------------------------------
    // Main test
    // ------------------------------------------------

    initial begin

        arst_n              = 0;
        wr_en               = 0;
        rd_en               = 0;
        wr_data             = '0;

        run_traffic         = 0;
        drain_enable        = 0;

        write_count         = 0;
        read_count          = 0;
        error_count         = 0;
        max_queue_size      = 0;
        full_blocked_count  = 0;
        empty_blocked_count = 0;

        expected_queue.delete();

        $display("\n======================================");
        $display(" FIFO CLOCK VARIATION TEST");
        $display("======================================");

        $display("DATA_WIDTH       = %0d", DATA_WIDTH);
        $display("FIFO DEPTH       = %0d", DEPTH);
        $display("ADDR_WIDTH       = %0d", ADDR_WIDTH);
        $display("PTR_WIDTH        = %0d", PTR_WIDTH);

        $display("Write clock period = %0t ns", WR_CLK_PERIOD);
        $display("Read clock period  = %0t ns", RD_CLK_PERIOD);

        $display("Write frequency    = %0.2f MHz",
                 1000.0 / WR_CLK_PERIOD);

        $display("Read frequency     = %0.2f MHz",
                 1000.0 / RD_CLK_PERIOD);

        // Reset
        #20;
        arst_n = 1;

        wait (dut.wr_rst_n && dut.rd_rst_n);

        repeat (5) @(posedge wr_clk);

        $display("\n[PHASE 1] Reset completed");

        // Start continuous traffic
        @(negedge wr_clk);
        run_traffic = 1;

        $display("\n[PHASE 2] Simultaneous read/write traffic started");

        // Run for 2000 write clock cycles
        repeat (2000) @(posedge wr_clk);

        run_traffic = 0;

        repeat (3) @(posedge wr_clk);

        $display("[PHASE 2] Traffic stopped");

        // Drain remaining data
        $display("\n[PHASE 3] Draining FIFO");

        @(negedge rd_clk);
        drain_enable = 1;

        wait (empty);

        #2;
        drain_enable = 0;

        repeat (3) @(posedge rd_clk);

        // ------------------------------------------------
        // Final checks
        // ------------------------------------------------

        if (write_count != read_count) begin
            $display("FAIL: Write/read transaction count mismatch");
            error_count++;
        end

        if (expected_queue.size() != 0) begin
            $display("FAIL: Reference queue is not empty");
            error_count++;
        end

        if (max_queue_size > DEPTH) begin
            $display("FAIL: Reference queue exceeded FIFO depth");
            error_count++;
        end

       // Full condition is required when write clock is faster
if ((WR_CLK_PERIOD < RD_CLK_PERIOD) &&
    (full_blocked_count == 0)) begin

    $display("FAIL: Full condition was not exercised");
    error_count++;

end

        if (empty_blocked_count == 0) begin
            $display("FAIL: Empty condition was not exercised");
            error_count++;
        end

        // ------------------------------------------------
        // Summary
        // ------------------------------------------------

        $display("\n======================================");
        $display(" CLOCK VARIATION TEST SUMMARY");
        $display("======================================");

        $display("Write clock period = %0.2f ns",
         $itor(WR_CLK_PERIOD) / 1000.0);

$display("Read clock period  = %0.2f ns",
         $itor(RD_CLK_PERIOD) / 1000.0);

        $display("Accepted writes    : %0d", write_count);
        $display("Accepted reads     : %0d", read_count);

        $display("Maximum queue size : %0d", max_queue_size);
        $display("Remaining queue    : %0d", expected_queue.size());

        $display("Blocked writes     : %0d", full_blocked_count);
        $display("Blocked reads      : %0d", empty_blocked_count);

        $display("Errors             : %0d", error_count);

        if (error_count == 0)
            $display("\nRESULT: CLOCK VARIATION TEST PASSED");
        else
            $display("\nRESULT: CLOCK VARIATION TEST FAILED");

        $display("======================================\n");

        $finish;
    end

    // Watchdog
    initial begin
        #100000;
        $fatal(1, "TIMEOUT: Clock variation test did not complete");
    end

endmodule

