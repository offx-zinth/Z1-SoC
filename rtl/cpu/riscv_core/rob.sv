//=============================================================================
// Module: rob
// Description: Reorder Buffer - In-order commit for out-of-order execution
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module rob #(
    parameter int ENTRIES = 256
)(
    input  logic        clk,
    input  logic        rst_n,
    
    // Allocate interface
    output logic        alloc_valid,
    output logic [7:0]  alloc_idx,
    output logic        full,
    
    // Writeback interface
    input  logic [7:0]  wb_rob_idx,
    input  logic [63:0] wb_result,
    input  logic        wb_valid,
    input  logic        wb_exception,
    input  logic [3:0]  wb_exception_code,
    
    // Retire interface
    output logic [7:0]  retire_rob_idx,
    output logic [4:0]  retire_arch_rd,
    output logic [7:0]  retire_phys_rd,
    output logic [63:0] retire_result,
    output logic        retire_valid,
    output logic        retire_has_rd,
    
    // Exception interface
    output logic        exception_pending,
    output logic [63:0] exception_pc,
    output logic [3:0]  exception_code
);

    localparam int IDX_WIDTH = $clog2(ENTRIES);

    //=========================================================================
    // ROB Entry Definition
    //=========================================================================
    typedef struct packed {
        logic           valid;
        logic           ready;
        logic [63:0]    pc;
        logic [4:0]     arch_rd;
        logic [7:0]     phys_rd;
        logic           has_rd;
        logic [63:0]    result;
        logic           exception;
        logic [3:0]     exception_code;
    } rob_entry_t;
    
    //=========================================================================
    // ROB Storage
    //=========================================================================
    rob_entry_t rob_entries [ENTRIES];
    logic [IDX_WIDTH-1:0] head_ptr;
    logic [IDX_WIDTH-1:0] tail_ptr;
    logic [IDX_WIDTH:0]   count;
    
    //=========================================================================
    // Allocation
    //=========================================================================
    assign full = (count == ENTRIES);
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tail_ptr <= '0;
            count <= '0;
            alloc_valid <= 1'b0;
            alloc_idx <= '0;
        end else begin
            // Allocate new entry
            if (alloc_valid && !full) begin
                tail_ptr <= tail_ptr + 1'b1;
                count <= count + 1'b1;
            end
            
            alloc_idx <= tail_ptr;
            alloc_valid <= !full;  // Simplified - connect to rename stage
        end
    end
    
    //=========================================================================
    // Writeback
    //=========================================================================
    integer i;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < ENTRIES; i = i + 1) begin
                rob_entries[i] <= '0;
            end
        end else begin
            // Write result to ROB entry
            if (wb_valid) begin
                rob_entries[wb_rob_idx].ready <= 1'b1;
                rob_entries[wb_rob_idx].result <= wb_result;
                rob_entries[wb_rob_idx].exception <= wb_exception;
                rob_entries[wb_rob_idx].exception_code <= wb_exception_code;
            end
        end
    end
    
    //=========================================================================
    // Retirement
    //=========================================================================
    logic can_retire;
    
    assign can_retire = rob_entries[head_ptr].valid && rob_entries[head_ptr].ready;
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            head_ptr <= '0;
            retire_valid <= 1'b0;
            retire_rob_idx <= '0;
            retire_arch_rd <= '0;
            retire_phys_rd <= '0;
            retire_result <= '0;
            retire_has_rd <= 1'b0;
            exception_pending <= 1'b0;
            exception_pc <= '0;
            exception_code <= '0;
        end else begin
            retire_valid <= 1'b0;
            
            if (can_retire && count > 0) begin
                // Check for exception first
                if (rob_entries[head_ptr].exception) begin
                    exception_pending <= 1'b1;
                    exception_pc <= rob_entries[head_ptr].pc;
                    exception_code <= rob_entries[head_ptr].exception_code;
                    
                    // Flush ROB on exception
                    head_ptr <= '0;
                    tail_ptr <= '0;
                    count <= '0;
                    
                    for (i = 0; i < ENTRIES; i = i + 1) begin
                        rob_entries[i].valid <= 1'b0;
                        rob_entries[i].ready <= 1'b0;
                    end
                end else begin
                    // Normal retirement
                    retire_valid <= 1'b1;
                    retire_rob_idx <= head_ptr;
                    retire_arch_rd <= rob_entries[head_ptr].arch_rd;
                    retire_phys_rd <= rob_entries[head_ptr].phys_rd;
                    retire_result <= rob_entries[head_ptr].result;
                    retire_has_rd <= rob_entries[head_ptr].has_rd;
                    
                    // Clear entry
                    rob_entries[head_ptr].valid <= 1'b0;
                    rob_entries[head_ptr].ready <= 1'b0;
                    
                    head_ptr <= head_ptr + 1'b1;
                    count <= count - 1'b1;
                end
            end
        end
    end

endmodule
