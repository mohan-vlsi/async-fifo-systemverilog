`timescale 1ns/1ps

module async_fifo_gray_assertions #(
    parameter int PTR_WIDTH = 5
)(
    input logic wr_clk,
    input logic rd_clk,

    input logic wr_rst_n,
    input logic rd_rst_n,

    input logic [PTR_WIDTH-1:0] wr_gray,
    input logic [PTR_WIDTH-1:0] rd_gray,

    input logic wr_en,
    input logic rd_en,
    input logic full,
    input logic empty
);

    logic wr_past_valid;
    logic rd_past_valid;

    // Track valid previous samples
    always_ff @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n)
            wr_past_valid <= 1'b0;
        else
            wr_past_valid <= 1'b1;
    end

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n)
            rd_past_valid <= 1'b0;
        else
            rd_past_valid <= 1'b1;
    end

    // Write Gray pointer must change by at most one bit
    property p_wr_gray_one_bit;
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        wr_past_valid |-> $onehot0(wr_gray ^ $past(wr_gray));
    endproperty

    // Read Gray pointer must change by at most one bit
    property p_rd_gray_one_bit;
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        rd_past_valid |-> $onehot0(rd_gray ^ $past(rd_gray));
    endproperty

    // Write pointer must not advance when FIFO is full
    property p_no_write_when_full;
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        (full && wr_en) |=> (wr_gray == $past(wr_gray));
    endproperty

    // Read pointer must not advance when FIFO is empty
    property p_no_read_when_empty;
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        (empty && rd_en) |=> (rd_gray == $past(rd_gray));
    endproperty

    // Assertion checks
    assert property (p_wr_gray_one_bit)
        else $error("ASSERTION FAILED: Write Gray pointer changed by more than one bit");

    assert property (p_rd_gray_one_bit)
        else $error("ASSERTION FAILED: Read Gray pointer changed by more than one bit");

    assert property (p_no_write_when_full)
        else $error("ASSERTION FAILED: Write pointer advanced while FIFO was full");

    assert property (p_no_read_when_empty)
        else $error("ASSERTION FAILED: Read pointer advanced while FIFO was empty");

endmodule
