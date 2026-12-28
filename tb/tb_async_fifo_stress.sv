
`timescale 1ns/1ps

module tb_async_fifo_stress;

    parameter int DATA_WIDTH = 8;
    parameter int ADDR_WIDTH = 4;
    parameter int DEPTH      = 16;

    localparam int PTR_WIDTH = ADDR_WIDTH + 1;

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
    // Write clock period = 10 ns
    // Read clock period  = 14 ns
    // Read clock has a 1 ns phase offset
    // ------------------------------------------------

    initial begin
        wr_clk = 0;
        forever #5 wr_clk = ~wr_clk;
    end

    initial begin
        rd_clk = 0;
        #1;
        forever #7 rd_clk = ~rd_clk;
    end

    // ------------------------------------------------
    // Write driver
    // Continuous write requests during stress phase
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
    // Continuous read requests during stress phase
    // Also supports final FIFO drain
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
    // Registered read output is checked after NBA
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
    // Main test sequence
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
        $display(" ASYNCHRONOUS FIFO STRESS TEST");
        $display("======================================");
        $display("DATA_WIDTH = %0d", DATA_WIDTH);
        $display("FIFO DEPTH = %0d", DEPTH);
        $display("ADDR_WIDTH = %0d", ADDR_WIDTH);
        $display("PTR_WIDTH  = %0d", PTR_WIDTH);
        $display("Write clock period = 10 ns");
        $display("Read clock period  = 14 ns");

        // Initial reset
        #20;
        arst_n = 1;

        wait (dut.wr_rst_n && dut.rd_rst_n);

        repeat (5) @(posedge wr_clk);

        $display("\n[PHASE 1] Reset completed");

        // Start continuous simultaneous traffic
        @(negedge wr_clk);
        run_traffic = 1;

        $display("\n[PHASE 2] Simultaneous read/write stress started");

        // Stress for 2000 write-clock cycles
        repeat (2000) @(posedge wr_clk);

        // Stop normal traffic
        run_traffic = 0;

        repeat (3) @(posedge wr_clk);

        $display("[PHASE 2] Stress traffic stopped");

        // Drain remaining FIFO contents
        $display("\n[PHASE 3] Draining remaining FIFO data");

        @(negedge rd_clk);
        drain_enable = 1;

        wait (empty);

        // Allow final scoreboard comparison to complete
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
            $display("FAIL: FIFO occupancy exceeded configured depth");
            error_count++;
        end

        if (full_blocked_count == 0) begin
            $display("FAIL: Full condition was not exercised");
            error_count++;
        end

        if (empty_blocked_count == 0) begin
            $display("FAIL: Empty condition was not exercised");
            error_count++;
        end

        // ------------------------------------------------
        // Final summary
        // ------------------------------------------------

        $display("\n======================================");
        $display(" FIFO STRESS TEST SUMMARY");
        $display("======================================");

        $display("Accepted writes      : %0d", write_count);
        $display("Accepted reads       : %0d", read_count);
        $display("Maximum queue size   : %0d", max_queue_size);
        $display("Remaining queue      : %0d", expected_queue.size());
        $display("Blocked writes       : %0d", full_blocked_count);
        $display("Blocked reads        : %0d", empty_blocked_count);
        $display("Errors               : %0d", error_count);

        if (error_count == 0)
            $display("\nRESULT: FIFO STRESS TEST PASSED");
        else
            $display("\nRESULT: FIFO STRESS TEST FAILED");

        $display("======================================\n");

        $finish;
    end

    // ------------------------------------------------
    // Simulation watchdog
    // ------------------------------------------------

    initial begin
        #100000;
        $fatal(1, "TIMEOUT: FIFO stress test did not complete");
    end

endmodule

