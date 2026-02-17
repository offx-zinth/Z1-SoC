//=============================================================================
// Module: rename_stage
// Description: Register Rename Stage - Maps architectural to physical registers
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module rename_stage (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        flush,
    
    // From ID
    input  logic [63:0] id_pc,
    input  logic [31:0] id_instr,
    input  logic [4:0]  id_rd,
    input  logic [4:0]  id_rs1,
    input  logic [4:0]  id_rs2,
    input  logic [6:0]  id_opcode,
    input  logic [2:0]  id_funct3,
    input  logic [6:0]  id_funct7,
    input  logic        id_valid,
    input  logic [31:0] id_imm,
    input  logic        id_is_branch,
    input  logic        id_is_jump,
    input  logic        id_is_load,
    input  logic        id_is_store,
    input  logic        id_is_alu,
    input  logic        id_uses_rs1,
    input  logic        id_uses_rs2,
    input  logic        id_uses_rd,
    
    // ROB interface
    output logic        rob_full,
    input  logic        rob_alloc_valid,
    input  logic [7:0]  rob_alloc_idx,
    
    // Physical register file
    output logic        prf_full,
    input  logic [7:0]  prf_free_reg,
    input  logic [63:0] rf_rs1_data,
    input  logic [63:0] rf_rs2_data,
    
    // To ISSUE
    output logic [63:0] ren_pc,
    output logic [4:0]  ren_arch_rd,
    output logic [7:0]  ren_phys_rd,
    output logic [4:0]  ren_arch_rs1,
    output logic [4:0]  ren_arch_rs2,
    output logic [7:0]  ren_phys_rs1,
    output logic [7:0]  ren_phys_rs2,
    output logic        ren_valid,
    output logic [63:0] ren_rs1_data,
    output logic [63:0] ren_rs2_data,
    output logic        ren_rs1_ready,
    output logic        ren_rs2_ready,
    output logic [7:0]  ren_rob_idx
);

    //=========================================================================
    // Register Map Table (RMT)
    //=========================================================================
    // Maps architectural registers to physical registers
    logic [7:0] rmt [32];  // 32 architectural registers
    
    // Free list for physical registers
    logic [7:0] free_list [384];
    logic [8:0] free_head;  // Head pointer (9 bits for up to 384 entries)
    logic [8:0] free_count; // Number of free registers
    
    //=========================================================================
    // RMT Management
    //=========================================================================
    
    // Initialize RMT (architectural registers map to themselves initially)
    integer i;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                rmt[i] <= i[7:0];  // Initial mapping
            end
            free_head <= 9'd32;  // First free register is 32
            free_count <= 9'd352;  // 384 - 32 = 352 free registers
        end else if (flush) begin
            // On flush, restore from checkpoint (simplified: reset)
            for (i = 0; i < 32; i = i + 1) begin
                rmt[i] <= i[7:0];
            end
            free_head <= 9'd32;
            free_count <= 9'd352;
        end else if (id_valid && id_uses_rd && !rob_full && !prf_full) begin
            // Allocate new physical register for destination
            rmt[id_rd] <= prf_free_reg;
        end
    end
    
    //=========================================================================
    // Free List Management
    //=========================================================================
    
    // Free list initialization
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 384; i = i + 1) begin
                if (i >= 32) begin
                    free_list[i] <= i[7:0];
                end
            end
        end
    end
    
    // Free register allocation
    assign prf_free_reg = free_list[free_head];
    assign prf_full = (free_count == 9'd0);
    assign rob_full = 1'b0;  // Simplified - connected to ROB full signal
    
    //=========================================================================
    // Source Register Lookup
    //=========================================================================
    
    // Get physical register numbers for sources
    logic [7:0] phys_rs1, phys_rs2;
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phys_rs1 <= 8'd0;
            phys_rs2 <= 8'd0;
        end else if (!stall) begin
            phys_rs1 <= rmt[id_rs1];
            phys_rs2 <= rmt[id_rs2];
        end
    end
    
    //=========================================================================
    // Pipeline Register
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ren_pc        <= 64'd0;
            ren_arch_rd   <= 5'd0;
            ren_phys_rd   <= 8'd0;
            ren_arch_rs1  <= 5'd0;
            ren_arch_rs2  <= 5'd0;
            ren_phys_rs1  <= 8'd0;
            ren_phys_rs2  <= 8'd0;
            ren_valid     <= 1'b0;
            ren_rs1_data  <= 64'd0;
            ren_rs2_data  <= 64'd0;
            ren_rs1_ready <= 1'b1;
            ren_rs2_ready <= 1'b1;
            ren_rob_idx   <= 8'd0;
        end else if (!stall) begin
            if (flush) begin
                ren_valid <= 1'b0;
            end else begin
                ren_pc        <= id_pc;
                ren_arch_rd   <= id_rd;
                ren_phys_rd   <= prf_free_reg;
                ren_arch_rs1  <= id_rs1;
                ren_arch_rs2  <= id_rs2;
                ren_phys_rs1  <= phys_rs1;
                ren_phys_rs2  <= phys_rs2;
                ren_valid     <= id_valid && !rob_full && (id_uses_rd ? !prf_full : 1'b1);
                ren_rs1_data  <= rf_rs1_data;
                ren_rs2_data  <= rf_rs2_data;
                ren_rs1_ready <= 1'b1;  // Simplified - actual readiness from ROB
                ren_rs2_ready <= 1'b1;
                ren_rob_idx   <= rob_alloc_idx;
            end
        end
    end

endmodule
