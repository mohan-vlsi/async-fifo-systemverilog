
`timescale 1ns/1ps

module tb_async_fifo_scoreboard;

    parameter DATA_WIDTH = 8;
    parameter ADDR_WIDTH = 4;
    parameter DEPTH      = 16;

    logic arst_n;

    logic wr_clk, rd_clk;
    logic wr_en, rd_en;

    logic [DATA_WIDTH-1:0] wr_data;
    logic [DATA_WIDTH-1:0] rd_data;

    logic full, empty;

    // Reference queue
    logic [DATA_WIDTH-1:0] expected_queue[$];

    integer write_count;
    integer read_count;
    integer errors;

    // DUT
    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .arst_n(arst_n),
        .wr_clk(wr_clk),
        .rd_clk(rd_clk),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .full(full),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .empty(empty)
    );

    // Independent clocks
    initial begin
        wr_clk = 0;
        forever #5 wr_clk = ~wr_clk;
    end

    initial begin
        rd_clk = 0;
        forever #7 rd_clk = ~rd_clk;
    end

    // Scoreboard: monitor accepted writes
    always @(posedge wr_clk) begin
        if (arst_n && dut.wr_rst_n &&
            wr_en && !full) begin

            expected_queue.push_back(wr_data);
            write_count++;

            $display(
                "[WRITE] Time=%0t Data=%h Queue_size=%0d",
                $time, wr_data, expected_queue.size()
            );
        end
    end

   
    // Scoreboard: monitor accepted reads
    logic [DATA_WIDTH-1:0] expected_data;

    always @(posedge rd_clk) begin

        if (arst_n && dut.rd_rst_n &&
            rd_en && !empty) begin

            if (expected_queue.size() == 0) begin
                $display("[ERROR] Scoreboard queue is empty!");
                errors++;
            end
            else begin

                // Save expected data before waiting
                expected_data = expected_queue[0];

                // Wait for DUT nonblocking assignments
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


    // Main test
    initial begin

        arst_n = 0;
        wr_en = 0;
        rd_en = 0;
        wr_data = 0;

        write_count = 0;
        read_count = 0;
        errors = 0;

        $display("----------------------------------");
        $display(" FIFO SCOREBOARD TEST STARTED");
        $display("----------------------------------");

        // Reset
        #30;
        arst_n = 1;

        repeat (5) @(posedge wr_clk);
        repeat (5) @(posedge rd_clk);

        // Phase 1: Write 16 different values
        $display("\nPHASE 1: FIFO WRITE");

        for (int i = 0; i < DEPTH; i++) begin

            @(negedge wr_clk);

            wr_data = $urandom_range(0, 255);
            wr_en = 1;

            @(posedge wr_clk);
            #1;
            wr_en = 0;

        end

        // Allow synchronization
        repeat (3) @(posedge rd_clk);

        // Phase 2: Read all values
        $display("\nPHASE 2: FIFO READ");

        for (int i = 0; i < DEPTH; i++) begin

            while (empty)
                @(negedge rd_clk);

            @(negedge rd_clk);
            rd_en = 1;

            @(posedge rd_clk);
            #1;
            rd_en = 0;

        end

        repeat (3) @(posedge rd_clk);

        // Final report
        $display("\n----------------------------------");
        $display(" SCOREBOARD SUMMARY");
        $display("----------------------------------");

        $display("Accepted writes : %0d", write_count);
        $display("Accepted reads  : %0d", read_count);
        $display("Remaining queue : %0d", expected_queue.size());
        $display("Errors          : %0d", errors);

        if (errors == 0 &&
            expected_queue.size() == 0 &&
            write_count == read_count) begin

            $display("RESULT: SCOREBOARD TEST PASSED");

        end
        else begin

            $display("RESULT: SCOREBOARD TEST FAILED");

        end

        $display("----------------------------------");

        #20;
        $finish;

    end

endmodule

