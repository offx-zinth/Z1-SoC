//=============================================================================
// Module: reset_sync
// Description: Reset synchronizer for proper reset release
// Version: 1.0
//=============================================================================

module reset_sync #(
    parameter int SYNC_STAGES = 2
)(
    input  logic    rst_n_in,
    input  logic    clk,
    output logic    rst_n_out
);

    logic [SYNC_STAGES-1:0] rst_n_shift;

    always_ff @(posedge clk or negedge rst_n_in) begin
        if (!rst_n_in) begin
            rst_n_shift <= {SYNC_STAGES{1'b0}};
        end else begin
            rst_n_shift <= {rst_n_shift[SYNC_STAGES-2:0], 1'b1};
        end
    end

    assign rst_n_out = rst_n_shift[SYNC_STAGES-1];

endmodule
