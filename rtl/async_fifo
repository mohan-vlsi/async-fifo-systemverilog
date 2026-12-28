`timescale 1ns/1ps
module async_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 4,
    parameter int DEPTH      = 16
)(
    input  logic                  arst_n,

    input  logic                  wr_clk,
    input  logic                  rd_clk,

    input  logic                  wr_en,
    input  logic [DATA_WIDTH-1:0] wr_data,
    output logic                  full,

    input  logic                  rd_en,
    output logic [DATA_WIDTH-1:0] rd_data,
    output logic                  empty
);

    localparam int PTR_WIDTH = ADDR_WIDTH + 1;

    // ------------------------------------------------
    // Reset synchronization
    // Asynchronous assertion, synchronous deassertion
    // ------------------------------------------------

   (* ASYNC_REG = "TRUE" *)
logic [1:0] wr_reset_pipe;

(* ASYNC_REG = "TRUE" *)
logic [1:0] rd_reset_pipe;
    logic wr_rst_n;
    logic rd_rst_n;

    always_ff @(posedge wr_clk or negedge arst_n) begin
        if (!arst_n)
            wr_reset_pipe <= 2'b00;
        else
            wr_reset_pipe <= {wr_reset_pipe[0], 1'b1};
    end

    always_ff @(posedge rd_clk or negedge arst_n) begin
        if (!arst_n)
            rd_reset_pipe <= 2'b00;
        else
            rd_reset_pipe <= {rd_reset_pipe[0], 1'b1};
    end

    assign wr_rst_n = wr_reset_pipe[1];
    assign rd_rst_n = rd_reset_pipe[1];

    // ------------------------------------------------
    // Binary and Gray pointers
    // ------------------------------------------------

    logic [PTR_WIDTH-1:0] wr_bin;
    logic [PTR_WIDTH-1:0] rd_bin;

    logic [PTR_WIDTH-1:0] wr_gray;
    logic [PTR_WIDTH-1:0] rd_gray;

    logic [PTR_WIDTH-1:0] wr_bin_next;
    logic [PTR_WIDTH-1:0] rd_bin_next;

    logic [PTR_WIDTH-1:0] wr_gray_next;
    logic [PTR_WIDTH-1:0] rd_gray_next;

    // ------------------------------------------------
    // Synchronized Gray pointers
    // ------------------------------------------------

    logic [PTR_WIDTH-1:0] rd_gray_sync;
    logic [PTR_WIDTH-1:0] wr_gray_sync;

    // ------------------------------------------------
    // Memory interface
    // ------------------------------------------------

    logic                  mem_wr_en;
    logic [ADDR_WIDTH-1:0] mem_wr_addr;
    logic [ADDR_WIDTH-1:0] mem_rd_addr;
    logic [DATA_WIDTH-1:0] mem_rd_data;

    // ------------------------------------------------
    // Accepted transactions
    // ------------------------------------------------

    logic write_accept;
    logic read_accept;

    assign write_accept = wr_en && !full && wr_rst_n;
    assign read_accept  = rd_en && !empty && rd_rst_n;

    assign mem_wr_en   = write_accept;
    assign mem_wr_addr = wr_bin[ADDR_WIDTH-1:0];
    assign mem_rd_addr = rd_bin[ADDR_WIDTH-1:0];

    // ------------------------------------------------
    // Binary to Gray conversion
    // ------------------------------------------------

    assign wr_gray_next = wr_bin_next ^ (wr_bin_next >> 1);
    assign rd_gray_next = rd_bin_next ^ (rd_bin_next >> 1);

    // ------------------------------------------------
    // Next pointer calculation
    // ------------------------------------------------

    always_comb begin
        wr_bin_next = wr_bin + write_accept;
        rd_bin_next = rd_bin + read_accept;
    end

    // ------------------------------------------------
    // Write pointer and full flag
    // ------------------------------------------------

    always_ff @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            wr_bin <= '0;
            wr_gray <= '0;
            full <= 1'b0;
        end
        else begin
            wr_bin <= wr_bin_next;
            wr_gray <= wr_gray_next;

            full <= (
                wr_gray_next ==
                {~rd_gray_sync[PTR_WIDTH-1:PTR_WIDTH-2],
                   rd_gray_sync[PTR_WIDTH-3:0]}
            );
        end
    end

    // ------------------------------------------------
    // Read pointer and empty flag
    // ------------------------------------------------

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            rd_bin <= '0;
            rd_gray <= '0;
            empty <= 1'b1;
            rd_data <= '0;
        end
        else begin
            rd_bin <= rd_bin_next;
            rd_gray <= rd_gray_next;

            empty <= (rd_gray_next == wr_gray_sync);

            if (read_accept)
                rd_data <= mem_rd_data;
        end
    end

    // ------------------------------------------------
    // Synchronize read pointer into write domain
    // ------------------------------------------------

    async_fifo_sync #(
        .WIDTH(PTR_WIDTH),
        .STAGES(2)
    ) u_rd_ptr_sync (
        .clk(wr_clk),
        .rst_n(wr_rst_n),
        .async_in(rd_gray),
        .sync_out(rd_gray_sync)
    );

    // ------------------------------------------------
    // Synchronize write pointer into read domain
    // ------------------------------------------------

    async_fifo_sync #(
        .WIDTH(PTR_WIDTH),
        .STAGES(2)
    ) u_wr_ptr_sync (
        .clk(rd_clk),
        .rst_n(rd_rst_n),
        .async_in(wr_gray),
        .sync_out(wr_gray_sync)
    );

    // ------------------------------------------------
    // FIFO memory
    // ------------------------------------------------

    async_fifo_memory #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_fifo_mem (
        .wr_clk(wr_clk),
        .wr_en(mem_wr_en),
        .wr_addr(mem_wr_addr),
        .wr_data(wr_data),
        .rd_addr(mem_rd_addr),
        .rd_data(mem_rd_data)
    );

    // ------------------------------------------------
    // Parameter checks
    // ------------------------------------------------

    initial begin
        if (ADDR_WIDTH < 2)
            $fatal(1, "ADDR_WIDTH must be at least 2");

        if (DEPTH != (1 << ADDR_WIDTH))
            $fatal(1, "DEPTH must equal 2**ADDR_WIDTH");

        if (DEPTH < 4)
            $fatal(1, "FIFO depth must be at least 4");
    end

endmodule

