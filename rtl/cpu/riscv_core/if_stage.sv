//=============================================================================
// Module: if_stage
// Description: Instruction Fetch Stage 1 - PC generation and I-Cache request
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module if_stage (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        flush,
    
    // Branch prediction
    input  logic        bp_pred_taken,
    input  logic [63:0] bp_pred_target,
    
    // From EX (branch misprediction)
    input  logic        ex_branch_mispred,
    input  logic [63:0] ex_branch_target,
    
    // To IF2
    output logic [63:0] if_pc,
    output logic        if_valid,
    output logic        if_branch_taken,
    output logic [63:0] if_branch_target,
    
    // I-Cache interface
    output logic [47:0] i_fetch_addr,
    output logic        i_fetch_req
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    logic [63:0]    pc_reg;
    logic [63:0]    pc_next;
    logic           pc_update_en;
    logic [63:0]    fetch_addr_aligned;
    
    //=========================================================================
    // PC Management
    //=========================================================================
    
    // PC register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc_reg <= 64'h0100_0000_0000;  // Boot address
        end else if (!stall || flush) begin
            if (flush || ex_branch_mispred) begin
                pc_reg <= ex_branch_target;
            end else begin
                pc_reg <= pc_next;
            end
        end
    end
    
    // Next PC logic
    always_comb begin
        if (ex_branch_mispred) begin
            // Misprediction recovery takes priority
            pc_next = ex_branch_target;
        end else if (flush) begin
            pc_next = pc_reg;  // Hold PC during flush
        end else if (bp_pred_taken) begin
            // Branch prediction - jump to predicted target
            pc_next = bp_pred_target;
        end else begin
            // Sequential fetch
            pc_next = pc_reg + 64'd16;  // Fetch 16 bytes (4 instructions, possible compressed)
        end
    end
    
    // Output PC
    assign if_pc = pc_reg;
    
    // Fetch address (aligned to cache line)
    assign fetch_addr_aligned = {pc_reg[47:4], 4'b0000};
    
    // I-Cache request
    assign i_fetch_addr = fetch_addr_aligned[47:0];
    assign i_fetch_req = !stall && !flush && !ex_branch_mispred;
    
    //=========================================================================
    // Valid signal
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if_valid <= 1'b0;
            if_branch_taken <= 1'b0;
            if_branch_target <= 64'd0;
        end else if (flush || ex_branch_mispred) begin
            if_valid <= 1'b0;
            if_branch_taken <= 1'b0;
        end else if (!stall) begin
            if_valid <= 1'b1;
            if_branch_taken <= bp_pred_taken;
            if_branch_target <= bp_pred_target;
        end
    end

endmodule
