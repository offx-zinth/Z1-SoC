//=============================================================================
// Module: branch_pred
// Description: Branch Prediction Unit - BTB + BHT + RAS
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module branch_pred #(
    parameter int BTB_ENTRIES = 8192,
    parameter int BHT_ENTRIES = 16384,
    parameter int RAS_ENTRIES = 32
)(
    input  logic        clk,
    input  logic        rst_n,
    
    // Prediction interface
    input  logic [63:0] fetch_pc,
    output logic        pred_taken,
    output logic [63:0] pred_target,
    
    // Update interface
    input  logic [63:0] update_pc,
    input  logic        update_taken,
    input  logic        update_valid,
    
    // Misprediction recovery
    input  logic        mispred_valid,
    input  logic [63:0] mispred_pc
);

    localparam int BTB_INDEX_WIDTH = $clog2(BTB_ENTRIES);
    localparam int BHT_INDEX_WIDTH = $clog2(BHT_ENTRIES);
    localparam int RAS_PTR_WIDTH = $clog2(RAS_ENTRIES);

    //=========================================================================
    // Branch Target Buffer (BTB)
    //=========================================================================
    // Direct-mapped for simplicity, set-associative in production
    logic [63:0]  btb_target [BTB_ENTRIES];
    logic [BTB_INDEX_WIDTH-1:0] btb_index;
    logic         btb_valid [BTB_ENTRIES];
    logic         btb_is_call [BTB_ENTRIES];
    logic         btb_is_ret [BTB_ENTRIES];
    
    assign btb_index = fetch_pc[BTB_INDEX_WIDTH+1:2];
    
    //=========================================================================
    // Branch History Table (BHT) - 2-bit saturating counter
    //=========================================================================
    logic [1:0] bht [BHT_ENTRIES];
    logic [BHT_INDEX_WIDTH-1:0] bht_index;
    
    assign bht_index = fetch_pc[BHT_INDEX_WIDTH+1:2];
    
    //=========================================================================
    // Return Address Stack (RAS)
    //=========================================================================
    logic [63:0] ras [RAS_ENTRIES];
    logic [RAS_PTR_WIDTH-1:0] ras_ptr;
    
    //=========================================================================
    // Prediction Logic
    //=========================================================================
    
    // Get prediction from BHT
    logic bht_pred;
    assign bht_pred = bht[bht_index][1];  // MSB of 2-bit counter
    
    // Check BTB for target
    logic btb_hit;
    assign btb_hit = btb_valid[btb_index];
    
    // Check for return instruction
    logic is_return;
    assign is_return = btb_is_ret[btb_index] && btb_hit;
    
    // Final prediction
    always_comb begin
        pred_taken = 1'b0;
        pred_target = 64'd0;
        
        if (is_return && (ras_ptr != {RAS_PTR_WIDTH{1'b0}})) begin
            // Return instruction - use RAS
            pred_taken = 1'b1;
            pred_target = ras[ras_ptr - 1'b1];
        end else if (btb_hit && bht_pred) begin
            // Branch in BTB and BHT predicts taken
            pred_taken = 1'b1;
            pred_target = btb_target[btb_index];
        end
    end

    //=========================================================================
    // Update Logic
    //=========================================================================
    logic [BTB_INDEX_WIDTH-1:0] update_btb_index;
    logic [BHT_INDEX_WIDTH-1:0] update_bht_index;
    
    assign update_btb_index = update_pc[BTB_INDEX_WIDTH+1:2];
    assign update_bht_index = update_pc[BHT_INDEX_WIDTH+1:2];
    
    integer i;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < BTB_ENTRIES; i = i + 1) begin
                btb_target[i] <= 64'd0;
                btb_valid[i] <= 1'b0;
                btb_is_call[i] <= 1'b0;
                btb_is_ret[i] <= 1'b0;
            end
            for (i = 0; i < BHT_ENTRIES; i = i + 1) begin
                bht[i] <= 2'b01;  // Weakly not taken
            end
            for (i = 0; i < RAS_ENTRIES; i = i + 1) begin
                ras[i] <= 64'd0;
            end
            ras_ptr <= {RAS_PTR_WIDTH{1'b0}};
        end else begin
            // BTB update
            if (update_valid) begin
                btb_valid[update_btb_index] <= 1'b1;
                // Target would come from execute stage
                
                // BHT update (2-bit saturating counter)
                if (update_taken) begin
                    if (bht[update_bht_index] != 2'b11) begin
                        bht[update_bht_index] <= bht[update_bht_index] + 1'b1;
                    end
                end else begin
                    if (bht[update_bht_index] != 2'b00) begin
                        bht[update_bht_index] <= bht[update_bht_index] - 1'b1;
                    end
                end
            end
            
            // RAS management (simplified)
            // Call: push return address
            // Return: pop
        end
    end

endmodule
