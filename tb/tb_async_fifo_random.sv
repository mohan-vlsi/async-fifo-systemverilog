
`timescale 1ns/1ps
`ifndef FIFO_TB_DATA_WIDTH
    `define FIFO_TB_DATA_WIDTH 8
`endif

`ifndef FIFO_TB_ADDR_WIDTH
    `define FIFO_TB_ADDR_WIDTH 4
`endif

`ifndef FIFO_TB_DEPTH
    `define FIFO_TB_DEPTH 16
`endif
module tb_async_fifo_random;

   parameter int DATA_WIDTH = `FIFO_TB_DATA_WIDTH;
parameter int ADDR_WIDTH = `FIFO_TB_ADDR_WIDTH;
parameter int DEPTH      = `FIFO_TB_DEPTH;

localparam int PTR_WIDTH = ADDR_WIDTH + 1;
    logic arst_n;
    logic wr_clk, rd_clk;
    logic wr_en, rd_en;

    logic [DATA_WIDTH-1:0] wr_data;
    logic [DATA_WIDTH-1:0] rd_data;

    logic full, empty;
    logic run_enable;

    // Reference scoreboard queue
    logic [DATA_WIDTH-1:0] expected_queue[$];

    logic [DATA_WIDTH-1:0] expected_data;

    integer write_count;
    integer read_count;
    integer errors;
    integer max_queue_size;

    // Random seed control
    integer seed;
    integer write_rng_seed;
    integer read_rng_seed;
    integer wr_seed_dummy;
    integer rd_seed_dummy;

    bit seed_ready;

    // ------------------------------------------------
    // DUT
    // ------------------------------------------------

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .arst_n  (arst_n),
        .wr_clk  (wr_clk),
        .rd_clk  (rd_clk),
        .wr_en   (wr_en),
        .wr_data (wr_data),
        .full    (full),
        .rd_en   (rd_en),
        .rd_data (rd_data),
        .empty   (empty)
    );

    // ------------------------------------------------
    // Gray-pointer assertions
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
    // Functional coverage
    // ------------------------------------------------

    async_fifo_coverage #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .DEPTH(DEPTH)
    ) fifo_cov (
        .wr_clk       (wr_clk),
        .rd_clk       (rd_clk),
        .arst_n       (arst_n),
        .wr_rst_n     (dut.wr_rst_n),
        .rd_rst_n     (dut.rd_rst_n),
        .wr_en        (wr_en),
        .rd_en        (rd_en),
        .full         (full),
        .empty        (empty),
        .write_accept (dut.write_accept),
        .read_accept  (dut.read_accept),
        .wr_bin       (dut.wr_bin),
        .rd_bin       (dut.rd_bin)
    );

    // ------------------------------------------------
    // Write clock: 10 ns period
    // ------------------------------------------------

    initial begin
        wr_clk = 0;
        forever #5 wr_clk = ~wr_clk;
    end

    // ------------------------------------------------
    // Read clock: 14 ns period, phase shifted by 1 ns
    // ------------------------------------------------

    initial begin
        rd_clk = 0;
        #1;
        forever #7 rd_clk = ~rd_clk;
    end

    // ------------------------------------------------
    // Write-side scoreboard monitor
    // ------------------------------------------------

    always @(posedge wr_clk) begin

        if (arst_n && dut.wr_rst_n &&
            wr_en && !full) begin

            expected_queue.push_back(wr_data);
            write_count++;

            if (expected_queue.size() > max_queue_size)
                max_queue_size = expected_queue.size();

        end
    end

    // ------------------------------------------------
    // Read-side scoreboard monitor
    // ------------------------------------------------

    always @(posedge rd_clk) begin

        if (arst_n && dut.rd_rst_n &&
            rd_en && !empty) begin

            if (expected_queue.size() == 0) begin

                $display("[ERROR] Scoreboard queue underflow");
                errors++;

            end
            else begin

                expected_data = expected_queue[0];

                // Allow DUT registered output to update
                #1;

                if (rd_data !== expected_data) begin

                    $display(
                        "[ERROR] Time=%0t Expected=%h Actual=%h",
                        $time, expected_data, rd_data
                    );

                    errors++;

                end
                else begin

                    $display(
                        "[READ PASS] Time=%0t Data=%h",
                        $time, rd_data
                    );

                end

                expected_queue.pop_front();
                read_count++;

            end
        end
    end

    // ------------------------------------------------
    // Random write driver
    // ------------------------------------------------

    initial begin

        wr_en = 0;
        wr_data = 0;

        wait (seed_ready);

        // Initialize write-driver random stream
        wr_seed_dummy = $urandom(write_rng_seed);

        wait (run_enable);

        while (run_enable) begin

            @(negedge wr_clk);

            if (run_enable) begin

                wr_en = ($urandom_range(0,99) < 65);
                wr_data = $urandom_range(0,255);

            end

        end

        wr_en = 0;

    end

    // ------------------------------------------------
    // Random read driver
    // ------------------------------------------------

    initial begin

        rd_en = 0;

        wait (seed_ready);

        // Initialize read-driver random stream
        rd_seed_dummy = $urandom(read_rng_seed);

        wait (run_enable);

        while (run_enable) begin

            @(negedge rd_clk);

            if (run_enable)
                rd_en = ($urandom_range(0,99) < 60);

        end

        rd_en = 0;

    end

    // ------------------------------------------------
    // Main test
    // ------------------------------------------------

    initial begin

        arst_n = 0;
        run_enable = 0;
        seed_ready = 0;

        write_count = 0;
        read_count = 0;
        errors = 0;
        max_queue_size = 0;

        // Read seed from simulator command line
        if (!$value$plusargs("SEED=%d", seed))
            seed = 1;

        // Separate seeds for write and read drivers
        write_rng_seed = seed;
        read_rng_seed  = seed + 1000;

        seed_ready = 1;

        $display("----------------------------------");
        $display(" FIFO RANDOM TEST STARTED");
        $display(" RANDOM SEED = %0d", seed);
        $display("----------------------------------");

        // --------------------------------------------
        // Reset
        // --------------------------------------------

        #30;
        arst_n = 1;

        repeat (5) @(posedge wr_clk);
        repeat (5) @(posedge rd_clk);

        $display("\nPHASE 1: RANDOM CONCURRENT TRAFFIC");

        run_enable = 1;

        // Run randomized traffic for 1000 write-clock cycles
        repeat (1000) @(posedge wr_clk);

        run_enable = 0;

        // Allow both drivers to stop
        repeat (3) @(posedge wr_clk);
        repeat (3) @(posedge rd_clk);

        // --------------------------------------------
        // PHASE 2: Drain remaining FIFO contents
        // --------------------------------------------

        $display("\nPHASE 2: DRAIN REMAINING DATA");

        while (!empty) begin

            @(negedge rd_clk);

            if (!empty) begin

                rd_en = 1;

                @(posedge rd_clk);
                #2;

                rd_en = 0;

            end

        end

        // Allow final scoreboard updates
        repeat (3) @(posedge rd_clk);

        // --------------------------------------------
        // Final report
        // --------------------------------------------

        $display("\n----------------------------------");
        $display(" RANDOM TEST SUMMARY");
        $display("----------------------------------");

        $display("Random seed     : %0d", seed);
        $display("Accepted writes : %0d", write_count);
        $display("Accepted reads  : %0d", read_count);
        $display("Maximum queue   : %0d", max_queue_size);
        $display("Remaining queue : %0d", expected_queue.size());
        $display("Errors          : %0d", errors);

        if (errors == 0 &&
            expected_queue.size() == 0 &&
            write_count == read_count) begin

            $display("RESULT: RANDOM TEST PASSED");

        end
        else begin

            $display("RESULT: RANDOM TEST FAILED");

        end

        $display("----------------------------------");

        #20;
        $finish;

    end

endmodule

