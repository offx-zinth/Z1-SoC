//=============================================================================
// Module: clock_gate
// Description: Integrated clock gating cell with test mode support
// Version: 1.0
//=============================================================================

module clock_gate (
    input  logic    clk_in,
    input  logic    clk_en,
    input  logic    test_en,
    output logic    clk_out
);

    logic clk_en_latch;

    // Latch enable signal on negative edge to prevent glitches
    always_latch begin
        if (~clk_in) begin
            clk_en_latch <= clk_en | test_en;
        end
    end

    // Gated clock output
    assign clk_out = clk_in & clk_en_latch;

    // Assertions
    `ifndef SYNTHESIS
    assert property (@(posedge clk_in) !$isunknown(clk_en))
        else $warning("clk_en is unknown");
    `endif

endmodule
