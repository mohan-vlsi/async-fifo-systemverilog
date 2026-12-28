
`timescale 1ns/1ps

module tb_async_fifo_reset;

    parameter int DATA_WIDTH = 8;
    parameter int ADDR_WIDTH = 4;
    parameter int DEPTH      = 16;

    logic arst_n;

    logic wr_clk, rd_clk;
    logic wr_en, rd_en;

    logic [DATA_WIDTH-1:0] wr_data;
    logic [DATA_WIDTH-1:0] rd_data;

    logic full, empty;

    logic write_traffic;
    logic read_traffic;

    integer errors;
    integer test_count;

    // ==================================================
    // DUT
    // ==================================================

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

async_fifo_reset_assertions #(
    .PTR_WIDTH(ADDR_WIDTH + 1)
) reset_sva (
    .wr_clk   (wr_clk),
    .rd_clk   (rd_clk),

    .arst_n   (arst_n),
    .wr_rst_n (dut.wr_rst_n),
    .rd_rst_n (dut.rd_rst_n),

    .wr_bin   (dut.wr_bin),
    .rd_bin   (dut.rd_bin),

    .wr_gray  (dut.wr_gray),
    .rd_gray  (dut.rd_gray),

    .full     (full),
    .empty    (empty)
);
    // ==================================================
    // CLOCK GENERATION
    // ==================================================

    initial begin
        wr_clk = 0;
        forever #5 wr_clk = ~wr_clk;
    end

    initial begin
        rd_clk = 0;
        #1;
        forever #7 rd_clk = ~rd_clk;
    end


    // ==================================================
    // CONTINUOUS WRITE TRAFFIC
    // ==================================================

    always @(negedge wr_clk) begin
        if (write_traffic) begin
            wr_en   = 1'b1;
            wr_data = $urandom_range(0, 255);
        end
        else begin
            wr_en = 1'b0;
        end
    end


    // ==================================================
    // CONTINUOUS READ TRAFFIC
    // ==================================================

    always @(negedge rd_clk) begin
        if (read_traffic)
            rd_en = 1'b1;
        else
            rd_en = 1'b0;
    end


    // ==================================================
    // RESET TASK
    // ==================================================

    task automatic apply_reset;

        begin
            // Stop traffic
            write_traffic = 0;
            read_traffic  = 0;

            wr_en = 0;
            rd_en = 0;

            // Assert asynchronous reset
            arst_n = 0;

            repeat (3) @(posedge wr_clk);
            repeat (3) @(posedge rd_clk);

            // Deassert reset
            arst_n = 1;

            // Wait for local reset release
            wait (dut.wr_rst_n == 1'b1);
            wait (dut.rd_rst_n == 1'b1);

            // Allow synchronizers and flags to settle
            repeat (3) @(posedge wr_clk);
            repeat (3) @(posedge rd_clk);

            #2;
        end

    endtask


    // ==================================================
    // WRITE TASK
    // ==================================================

    task automatic write_word(
        input logic [DATA_WIDTH-1:0] data
    );

        begin
            @(negedge wr_clk);

            if (full) begin
                $display("[ERROR] FIFO full during write");
                errors++;
            end
            else begin
                wr_en   = 1'b1;
                wr_data = data;

                @(posedge wr_clk);
                #1;

                wr_en = 0;

                $display("[WRITE PASS] Data=%h", data);
            end
        end

    endtask


    // ==================================================
    // READ TASK
    // ==================================================

    task automatic read_word(
        input logic [DATA_WIDTH-1:0] expected
    );

        integer timeout_count;

        begin
            timeout_count = 0;

            // Wait until data becomes visible in read domain
            while (empty && timeout_count < 10) begin
                @(negedge rd_clk);
                timeout_count++;
            end

            if (empty) begin
                $display("[ERROR] Timeout waiting for FIFO data");
                errors++;
            end
            else begin
                @(negedge rd_clk);

                rd_en = 1'b1;

                @(posedge rd_clk);
                #1;

                if (rd_data !== expected) begin
                    $display(
                        "[ERROR] Expected=%h Actual=%h Time=%0t",
                        expected, rd_data, $time
                    );
                    errors++;
                end
                else begin
                    $display(
                        "[READ PASS] Expected=%h Actual=%h",
                        expected, rd_data
                    );
                end

                rd_en = 0;
            end
        end

    endtask


    // ==================================================
    // RESET STATE CHECK
    // ==================================================

    task automatic check_reset_state;

        begin
            #1;

            if (empty && !full &&
                dut.wr_bin == 0 &&
                dut.rd_bin == 0) begin

                $display("[PASS] FIFO reset state verified");
                test_count++;

            end
            else begin

                $display(
                    "[ERROR] Reset state incorrect: full=%b empty=%b wr_bin=%0d rd_bin=%0d",
                    full, empty, dut.wr_bin, dut.rd_bin
                );

                errors++;

            end
        end

    endtask


    // ==================================================
    // MAIN TEST
    // ==================================================

    initial begin

        arst_n = 0;

        wr_en = 0;
        rd_en = 0;
        wr_data = 0;

        write_traffic = 0;
        read_traffic  = 0;

        errors = 0;
        test_count = 0;

        $display("\n========================================");
        $display(" ASYNCHRONOUS FIFO RESET TEST STARTED");
        $display("========================================");


        // ------------------------------------------------
        // PHASE 1: INITIAL RESET
        // ------------------------------------------------

        $display("\nPHASE 1: INITIAL RESET");

        apply_reset();
        check_reset_state();


        // ------------------------------------------------
        // PHASE 2: RESET WITH STORED DATA
        // ------------------------------------------------

        $display("\nPHASE 2: RESET WITH STORED DATA");

        write_word(8'h11);
        write_word(8'h22);
        write_word(8'h33);
        write_word(8'h44);
        write_word(8'h55);

        // Allow write pointer synchronization
        repeat (4) @(posedge rd_clk);
        #2;

        if (!empty) begin
            $display("[PASS] FIFO contains data before reset");
            test_count++;
        end
        else begin
            $display("[ERROR] FIFO unexpectedly empty");
            errors++;
        end

        // Reset discards pending data
        apply_reset();

        check_reset_state();

        // Verify that old data is not accessible
        @(negedge rd_clk);
        rd_en = 1;

        @(posedge rd_clk);
        #1;

        if (empty && dut.rd_bin == 0) begin
            $display("[PASS] Old FIFO data discarded after reset");
            test_count++;
        end
        else begin
            $display("[ERROR] Old FIFO data may still be accessible");
            errors++;
        end

        rd_en = 0;


        // ------------------------------------------------
        // PHASE 3: RESET DURING WRITE TRAFFIC
        // ------------------------------------------------

        $display("\nPHASE 3: RESET DURING WRITE TRAFFIC");

        write_traffic = 1;

        repeat (10) @(posedge wr_clk);

        $display("[INFO] Write traffic active: wr_en=%b", wr_en);

        // Assert reset during active writes
        arst_n = 0;

        repeat (3) @(posedge wr_clk);
        repeat (3) @(posedge rd_clk);

        write_traffic = 0;
        wr_en = 0;

        arst_n = 1;

        wait (dut.wr_rst_n == 1'b1);
        wait (dut.rd_rst_n == 1'b1);

        repeat (3) @(posedge wr_clk);
        repeat (3) @(posedge rd_clk);

        #2;
        check_reset_state();


        // ------------------------------------------------
        // PHASE 4: RESET DURING READ TRAFFIC
        // ------------------------------------------------

        $display("\nPHASE 4: RESET DURING READ TRAFFIC");

        // Preload FIFO
        write_word(8'hA1);
        write_word(8'hB2);
        write_word(8'hC3);
        write_word(8'hD4);
        write_word(8'hE5);
        write_word(8'hF6);

        // Wait for data visibility
        repeat (4) @(posedge rd_clk);

        read_traffic = 1;

        repeat (3) @(posedge rd_clk);

        $display("[INFO] Read traffic active: rd_en=%b", rd_en);

        // Assert reset during active reads
        arst_n = 0;

        repeat (3) @(posedge wr_clk);
        repeat (3) @(posedge rd_clk);

        read_traffic = 0;
        rd_en = 0;

        arst_n = 1;

        wait (dut.wr_rst_n == 1'b1);
        wait (dut.rd_rst_n == 1'b1);

        repeat (3) @(posedge wr_clk);
        repeat (3) @(posedge rd_clk);

        #2;
        check_reset_state();


        // ------------------------------------------------
        // PHASE 5: POST-RESET DATA INTEGRITY
        // ------------------------------------------------

        $display("\nPHASE 5: POST-RESET WRITE AND READ");

        write_word(8'h10);
        write_word(8'h20);
        write_word(8'h30);
        write_word(8'h40);

        // Allow write pointer synchronization
        repeat (4) @(posedge rd_clk);
        #2;

        read_word(8'h10);
        read_word(8'h20);
        read_word(8'h30);
        read_word(8'h40);

        // Allow final read pointer synchronization
        repeat (4) @(posedge wr_clk);
        repeat (2) @(posedge rd_clk);

        #2;

        if (empty && !full) begin
            $display("[PASS] FIFO returned to empty state");
            test_count++;
        end
        else begin
            $display("[ERROR] Final FIFO flags incorrect: full=%b empty=%b",
                     full, empty);
            errors++;
        end


        // ------------------------------------------------
        // FINAL SUMMARY
        // ------------------------------------------------

        $display("\n========================================");
        $display(" RESET TEST SUMMARY");
        $display("========================================");

        $display("Successful checks : %0d", test_count);
        $display("Errors            : %0d", errors);

        if (errors == 0) begin
            $display("RESULT: RESET TEST PASSED");
        end
        else begin
            $display("RESULT: RESET TEST FAILED");
        end

        $display("========================================");

        #20;
        $finish;

    end

endmodule

