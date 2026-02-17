//=============================================================================
// Module: issue_stage
// Description: Issue Stage - Issue queue and wakeup/select logic
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module issue_stage (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        flush,
    
    // From REN
    input  logic [63:0] ren_pc,
    input  logic [4:0]  ren_arch_rd,
    input  logic [7:0]  ren_phys_rd,
    input  logic [7:0]  ren_phys_rs1,
    input  logic [7:0]  ren_phys_rs2,
    input  logic        ren_valid,
    input  logic [63:0] ren_rs1_data,
    input  logic [63:0] ren_rs2_data,
    input  logic        ren_rs1_ready,
    input  logic        ren_rs2_ready,
    input  logic [7:0]  ren_rob_idx,
    
    // From WB (wake-up)
    input  logic [7:0]  wb_phys_rd,
    input  logic [63:0] wb_result,
    input  logic        wb_valid,
    
    // To EX
    output logic [63:0] issue_pc,
    output logic [7:0]  issue_phys_rd,
    output logic [7:0]  issue_phys_rs1,
    output logic [7:0]  issue_phys_rs2,
    output logic [63:0] issue_rs1_data,
    output logic [63:0] issue_rs2_data,
    output logic        issue_valid,
    output logic [7:0]  issue_rob_idx,
    output logic [3:0]  issue_ex_unit,
    output logic [31:0] issue_instr
);

    //=========================================================================
    // Issue Queue Parameters
    //=========================================================================
    localparam int IQ_ENTRIES = 64;
    localparam int IQ_IDX_WIDTH = $clog2(IQ_ENTRIES);
    
    //=========================================================================
    // Issue Queue Entry
    //=========================================================================
    typedef struct packed {
        logic [63:0]    pc;
        logic [7:0]     phys_rd;
        logic [7:0]     phys_rs1;
        logic [7:0]     phys_rs2;
        logic [63:0]    rs1_data;
        logic [63:0]    rs2_data;
        logic           rs1_ready;
        logic           rs2_ready;
        logic [7:0]     rob_idx;
        logic [3:0]     ex_unit;
        logic           valid;
        logic           issued;
    } iq_entry_t;
    
    //=========================================================================
    // Issue Queue Storage
    //=========================================================================
    iq_entry_t iq [IQ_ENTRIES];
    logic [IQ_IDX_WIDTH-1:0] iq_head;
    logic [IQ_IDX_WIDTH-1:0] iq_tail;
    logic [IQ_IDX_WIDTH:0]   iq_count;
    
    //=========================================================================
    // Wakeup Logic
    //=========================================================================
    // Broadcast bus for wakeup - when instruction writes back, wake up
    // dependent instructions in the issue queue
    
    integer j;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (j = 0; j < IQ_ENTRIES; j = j + 1) begin
                iq[j] <= '0;
            end
            iq_head <= '0;
            iq_tail <= '0;
            iq_count <= '0;
        end else if (flush) begin
            for (j = 0; j < IQ_ENTRIES; j = j + 1) begin
                iq[j].valid <= 1'b0;
            end
            iq_head <= '0;
            iq_tail <= '0;
            iq_count <= '0;
        end else begin
            // Wakeup: Check if waiting on completed instruction
            for (j = 0; j < IQ_ENTRIES; j = j + 1) begin
                if (iq[j].valid && !iq[j].rs1_ready) begin
                    if (wb_valid && (iq[j].phys_rs1 == wb_phys_rd)) begin
                        iq[j].rs1_data <= wb_result;
                        iq[j].rs1_ready <= 1'b1;
                    end
                end
                if (iq[j].valid && !iq[j].rs2_ready) begin
                    if (wb_valid && (iq[j].phys_rs2 == wb_phys_rd)) begin
                        iq[j].rs2_data <= wb_result;
                        iq[j].rs2_ready <= 1'b1;
                    end
                end
            end
            
            // Dispatch: Add new entry
            if (ren_valid && (iq_count < IQ_ENTRIES)) begin
                iq[iq_tail].pc         <= ren_pc;
                iq[iq_tail].phys_rd    <= ren_phys_rd;
                iq[iq_tail].phys_rs1   <= ren_phys_rs1;
                iq[iq_tail].phys_rs2   <= ren_phys_rs2;
                iq[iq_tail].rs1_data   <= ren_rs1_data;
                iq[iq_tail].rs2_data   <= ren_rs2_data;
                iq[iq_tail].rs1_ready  <= ren_rs1_ready;
                iq[iq_tail].rs2_ready  <= ren_rs2_ready;
                iq[iq_tail].rob_idx    <= ren_rob_idx;
                iq[iq_tail].valid      <= 1'b1;
                iq[iq_tail].issued     <= 1'b0;
                iq_tail                <= iq_tail + 1'b1;
                iq_count               <= iq_count + 1'b1;
            end
            
            // Issue: Mark entry as issued
            if (issue_valid && !stall) begin
                iq[iq_head].issued <= 1'b1;
                iq[iq_head].valid <= 1'b0;
                iq_head <= iq_head + 1'b1;
                iq_count <= iq_count - 1'b1;
            end
        end
    end
    
    //=========================================================================
    // Select Logic (Oldest-Ready)
    //=========================================================================
    // Find oldest ready instruction
    
    logic [IQ_IDX_WIDTH-1:0] select_idx;
    logic                    select_found;
    
    always_comb begin
        select_idx = iq_head;
        select_found = 1'b0;
        
        // Simple: just check head entry
        if (iq[iq_head].valid && iq[iq_head].rs1_ready && iq[iq_head].rs2_ready) begin
            select_found = 1'b1;
        end
    end
    
    //=========================================================================
    // Issue Output
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            issue_pc        <= 64'd0;
            issue_phys_rd   <= 8'd0;
            issue_phys_rs1  <= 8'd0;
            issue_phys_rs2  <= 8'd0;
            issue_rs1_data  <= 64'd0;
            issue_rs2_data  <= 64'd0;
            issue_valid     <= 1'b0;
            issue_rob_idx   <= 8'd0;
            issue_ex_unit   <= 4'd0;
            issue_instr     <= 32'd0;
        end else if (!stall) begin
            if (flush) begin
                issue_valid <= 1'b0;
            end else if (select_found) begin
                issue_pc        <= iq[select_idx].pc;
                issue_phys_rd   <= iq[select_idx].phys_rd;
                issue_phys_rs1  <= iq[select_idx].phys_rs1;
                issue_phys_rs2  <= iq[select_idx].phys_rs2;
                issue_rs1_data  <= iq[select_idx].rs1_data;
                issue_rs2_data  <= iq[select_idx].rs2_data;
                issue_valid     <= 1'b1;
                issue_rob_idx   <= iq[select_idx].rob_idx;
                issue_ex_unit   <= iq[select_idx].ex_unit;
            end else begin
                issue_valid <= 1'b0;
            end
        end
    end

endmodule
