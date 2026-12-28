
`timescale 1ns/1ps

module tb_async_fifo;

    parameter DATA_WIDTH = 8;
    parameter ADDR_WIDTH = 4;
    parameter DEPTH      = 16;

    logic arst_n;

    logic wr_clk;
    logic rd_clk;

    logic wr_en;
    logic [DATA_WIDTH-1:0] wr_data;
    logic full;

    logic rd_en;
    logic [DATA_WIDTH-1:0] rd_data;
    logic empty;

    integer i;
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

    // Write clock: 10 ns period
    initial begin
        wr_clk = 0;
        forever #5 wr_clk = ~wr_clk;
    end

    // Read clock: 14 ns period
    initial begin
        rd_clk = 0;
        forever #7 rd_clk = ~rd_clk;
    end

    // Write transaction
    task automatic write_data(input logic [7:0] data);
        begin
            @(negedge wr_clk);

            if (full) begin
                $display("ERROR: FIFO full before write");
                errors++;
            end

            wr_data = data;
            wr_en   = 1'b1;

            @(posedge wr_clk);
            #1;
            wr_en = 1'b0;
        end
    endtask

    // Read transaction and data checking
    task automatic read_data(input logic [7:0] expected);
        begin
            // Wait until data becomes visible
            while (empty)
                @(negedge rd_clk);

            rd_en = 1'b0;
            @(negedge rd_clk);
            rd_en = 1'b1;

            @(posedge rd_clk);
            #1;

            if (rd_data !== expected) begin
                $display(
                    "ERROR: Expected=%h Actual=%h Time=%0t",
                    expected, rd_data, $time
                );
                errors++;
            end
            else begin
                $display(
                    "PASS: Expected=%h Actual=%h Time=%0t",
                    expected, rd_data, $time
                );
            end

            rd_en = 1'b0;
        end
    endtask

    // Main test
    initial begin

        arst_n = 0;
        wr_en  = 0;
        rd_en  = 0;
        wr_data = 0;
        errors = 0;

        $display("----------------------------------");
        $display(" ASYNCHRONOUS FIFO TEST STARTED");
        $display("----------------------------------");

        // Reset
        #30;
        arst_n = 1'b1;

        repeat (5) @(posedge wr_clk);
        repeat (5) @(posedge rd_clk);

        #1;

        if (empty !== 1'b1 || full !== 1'b0) begin
            $display("ERROR: Reset status incorrect");
            errors++;
        end
        else begin
            $display("PASS: Reset status");
        end

        // Write all 16 entries
        $display("\nTEST 1: FIFO FILL");

        for (i = 0; i < DEPTH; i = i + 1)
            write_data(i + 8'h10);

        repeat (2) @(posedge wr_clk);
        #1;

        if (full !== 1'b1) begin
            $display("ERROR: FULL flag not asserted");
            errors++;
        end
        else begin
            $display("PASS: FIFO FULL detected");
        end
                // Attempt write when FIFO is full
        @(negedge wr_clk);
        wr_en   = 1'b1;
        wr_data = 8'hEE;

        @(posedge wr_clk);
        #1;
        wr_en = 1'b0;

        if (full !== 1'b1) begin
            $display("ERROR: Overflow protection failed");
            errors++;
        end
        else begin
            $display("PASS: Overflow protection");
        end
        // Read all 16 entries
        $display("\nTEST 2: FIFO DRAIN");

        for (i = 0; i < DEPTH; i = i + 1)
            read_data(i + 8'h10);

        repeat (3) @(posedge rd_clk);
        #1;

        if (empty !== 1'b1) begin
            $display("ERROR: EMPTY flag not asserted");
            errors++;
        end
        else begin
            $display("PASS: FIFO EMPTY detected");
        end
               // Attempt read when FIFO is empty
        @(negedge rd_clk);
        rd_en = 1'b1;

        @(posedge rd_clk);
        #1;
        rd_en = 1'b0;

        if (empty !== 1'b1) begin
            $display("ERROR: Underflow protection failed");
            errors++;
        end
        else begin
            $display("PASS: Underflow protection");
        end
        // Final result
        $display("\n----------------------------------");

        if (errors == 0)
            $display("TEST PASSED: ALL CHECKS SUCCESSFUL");
        else
            $display("TEST FAILED: %0d ERRORS", errors);

        $display("----------------------------------");

        #20;
        $finish;
    end

endmodule

