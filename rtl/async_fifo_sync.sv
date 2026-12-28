`timescale 1ns/1ps
module async_fifo_sync #(
    parameter int WIDTH  = 5,
    parameter int STAGES = 2
)(
    input  logic             clk,
    input  logic             rst_n,
    input  logic [WIDTH-1:0] async_in,
    output logic [WIDTH-1:0] sync_out
);

    (* ASYNC_REG = "TRUE" *)
    logic [WIDTH-1:0] sync_ff [0:STAGES-1];

    integer i;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < STAGES; i = i + 1)
                sync_ff[i] <= '0;
        end
        else begin
            sync_ff[0] <= async_in;

            for (i = 1; i < STAGES; i = i + 1)
                sync_ff[i] <= sync_ff[i-1];
        end
    end
initial begin
    if (STAGES < 2)
        $fatal(1, "Synchronizer must have at least 2 stages");
end
    assign sync_out = sync_ff[STAGES-1];

endmodule
