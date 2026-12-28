`timescale 1ns/1ps

module async_fifo_reset_assertions #(
    parameter int PTR_WIDTH = 5
)(
    input logic wr_clk,
    input logic rd_clk,

    input logic arst_n,
    input logic wr_rst_n,
    input logic rd_rst_n,

    input logic [PTR_WIDTH-1:0] wr_bin,
    input logic [PTR_WIDTH-1:0] rd_bin,

    input logic [PTR_WIDTH-1:0] wr_gray,
    input logic [PTR_WIDTH-1:0] rd_gray,

    input logic full,
    input logic empty
);

    // ------------------------------------------------
    // 1. Asynchronous reset assertion
    // ------------------------------------------------

    // Write-domain reset must assert when global reset asserts.
    always @(negedge arst_n) begin
        #1;
        assert (wr_rst_n == 1'b0)
            else $error("RESET ASSERTION FAILED: wr_rst_n did not assert");
    end

    // Read-domain reset must assert when global reset asserts.
    always @(negedge arst_n) begin
        #1;
        assert (rd_rst_n == 1'b0)
            else $error("RESET ASSERTION FAILED: rd_rst_n did not assert");
    end


    // ------------------------------------------------
    // 2. Write-domain reset release
    // ------------------------------------------------

    property p_wr_reset_release;
        @(posedge wr_clk)
        disable iff (!arst_n)
        $rose(wr_rst_n) |-> $past(wr_rst_n) == 1'b0;
    endproperty

    assert property (p_wr_reset_release)
        else $error("RESET ASSERTION FAILED: Write reset release issue");


    // ------------------------------------------------
    // 3. Read-domain reset release
    // ------------------------------------------------

    property p_rd_reset_release;
        @(posedge rd_clk)
        disable iff (!arst_n)
        $rose(rd_rst_n) |-> $past(rd_rst_n) == 1'b0;
    endproperty

    assert property (p_rd_reset_release)
        else $error("RESET ASSERTION FAILED: Read reset release issue");


    // ------------------------------------------------
    // 4. Write pointer and flag reset values
    // ------------------------------------------------

    property p_wr_reset_values;
        @(posedge wr_clk)
        !wr_rst_n |-> (
            wr_bin == '0 &&
            wr_gray == '0 &&
            full == 1'b0
        );
    endproperty

    assert property (p_wr_reset_values)
        else $error("RESET ASSERTION FAILED: Write-domain reset values incorrect");


    // ------------------------------------------------
    // 5. Read pointer and flag reset values
    // ------------------------------------------------

    property p_rd_reset_values;
        @(posedge rd_clk)
        !rd_rst_n |-> (
            rd_bin == '0 &&
            rd_gray == '0 &&
            empty == 1'b1
        );
    endproperty

    assert property (p_rd_reset_values)
        else $error("RESET ASSERTION FAILED: Read-domain reset values incorrect");

endmodule
