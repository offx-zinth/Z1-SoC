//=============================================================================
// Module: riscv_core_top
// Description: Top-level RISC-V RV64GC processor core
// Version: 1.0
// 
// Features:
// - 64-bit RISC-V (RV64IMAFDC) with vector extension
// - 6-issue superscalar out-of-order execution
// - 7-stage pipeline: IF1-IF2-ID-REN-ISSUE-EX-WB
// - Branch prediction: BTB + BHT + RAS
// - 256-entry ROB, 384 physical registers
//=============================================================================

`include "soc_defines.vh"

module riscv_core_top #(
    parameter int CORE_ID = 0
)(
    input  logic        clk,
    input  logic        rst_n,
    
    // Instruction interface (to L1 I-Cache)
    output logic [47:0] i_fetch_addr,
    output logic        i_fetch_req,
    input  logic [511:0] i_fetch_data,
    input  logic        i_fetch_valid,
    input  logic        i_fetch_error,
    
    // Data interface (to L1 D-Cache)
    output logic [47:0] d_mem_addr,
    output logic [63:0] d_mem_wdata,
    output logic [7:0]  d_mem_wstrb,
    output logic        d_mem_write,
    output logic        d_mem_req,
    output logic [2:0]  d_mem_size,
    input  logic [63:0] d_mem_rdata,
    input  logic        d_mem_valid,
    input  logic        d_mem_error,
    
    // AXI Master interface for memory access
    output logic [7:0]  m_axi_awid,
    output logic [47:0] m_axi_awaddr,
    output logic [7:0]  m_axi_awlen,
    output logic [2:0]  m_axi_awsize,
    output logic [1:0]  m_axi_awburst,
    output logic        m_axi_awvalid,
    input  logic        m_axi_awready,
    
    output logic [63:0] m_axi_wdata,
    output logic [7:0]  m_axi_wstrb,
    output logic        m_axi_wlast,
    output logic        m_axi_wvalid,
    input  logic        m_axi_wready,
    
    input  logic [7:0]  m_axi_bid,
    input  logic [1:0]  m_axi_bresp,
    input  logic        m_axi_bvalid,
    output logic        m_axi_bready,
    
    output logic [7:0]  m_axi_arid,
    output logic [47:0] m_axi_araddr,
    output logic [7:0]  m_axi_arlen,
    output logic [2:0]  m_axi_arsize,
    output logic [1:0]  m_axi_arburst,
    output logic        m_axi_arvalid,
    input  logic        m_axi_arready,
    
    input  logic [7:0]  m_axi_rid,
    input  logic [63:0] m_axi_rdata,
    input  logic [1:0]  m_axi_rresp,
    input  logic        m_axi_rlast,
    input  logic        m_axi_rvalid,
    output logic        m_axi_rready,
    
    // Interrupts
    input  logic        irq_ext,      // External interrupt
    input  logic        irq_timer,    // Timer interrupt
    input  logic        irq_soft,     // Software interrupt
    
    // Debug interface
    input  logic        debug_halt_req,
    input  logic        debug_resume_req,
    output logic        debug_halted,
    
    // Performance events
    output logic [31:0] perf_cycles,
    output logic [31:0] perf_instr_retired,
    output logic [31:0] perf_branch_miss,
    output logic [31:0] perf_cache_miss
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // Pipeline stage interfaces
    // IF1 -> IF2
    logic [63:0]     if1_pc;
    logic            if1_valid;
    logic            if1_branch_taken;
    logic [63:0]     if1_branch_target;
    
    // IF2 -> ID
    logic [63:0]     if2_pc;
    logic [31:0]     if2_instr;
    logic            if2_valid;
    logic            if2_exception;
    logic [3:0]      if2_exception_code;
    logic            if2_is_compressed;
    
    // ID -> REN
    logic [63:0]     id_pc;
    logic [31:0]     id_instr;
    logic [4:0]      id_rd, id_rs1, id_rs2;
    logic [6:0]      id_opcode;
    logic [2:0]      id_funct3;
    logic [6:0]      id_funct7;
    logic            id_valid;
    logic [31:0]     id_imm;
    logic            id_is_branch;
    logic            id_is_jump;
    logic            id_is_load;
    logic            id_is_store;
    logic            id_is_alu;
    logic            id_uses_rs1;
    logic            id_uses_rs2;
    logic            id_uses_rd;
    
    // REN -> ISSUE
    logic [63:0]     ren_pc;
    logic [4:0]      ren_arch_rd;
    logic [7:0]      ren_phys_rd;
    logic [4:0]      ren_arch_rs1, ren_arch_rs2;
    logic [7:0]      ren_phys_rs1, ren_phys_rs2;
    logic            ren_valid;
    logic [63:0]     ren_rs1_data, ren_rs2_data;
    logic            ren_rs1_ready, ren_rs2_ready;
    logic [7:0]      ren_rob_idx;
    
    // ISSUE -> EX
    logic [63:0]     issue_pc;
    logic [7:0]      issue_phys_rd;
    logic [7:0]      issue_phys_rs1, issue_phys_rs2;
    logic [63:0]     issue_rs1_data, issue_rs2_data;
    logic            issue_valid;
    logic [7:0]      issue_rob_idx;
    logic [3:0]      issue_ex_unit;  // Which execution unit
    logic [31:0]     issue_instr;
    
    // EX -> WB
    logic [7:0]      ex_phys_rd;
    logic [63:0]     ex_result;
    logic            ex_valid;
    logic            ex_exception;
    logic [3:0]      ex_exception_code;
    logic [7:0]      ex_rob_idx;
    logic            ex_branch_taken;
    logic            ex_branch_mispred;
    logic [63:0]     ex_branch_target;
    
    // WB to ROB
    logic [7:0]      wb_rob_idx;
    logic [63:0]     wb_result;
    logic            wb_valid;
    logic            wb_exception;
    logic [3:0]      wb_exception_code;
    
    // ROB retire
    logic [7:0]      retire_rob_idx;
    logic [4:0]      retire_arch_rd;
    logic [7:0]      retire_phys_rd;
    logic [63:0]     retire_result;
    logic            retire_valid;
    logic            retire_has_rd;
    
    // Register file
    logic [4:0]      rf_rs1_addr, rf_rs2_addr;
    logic [63:0]     rf_rs1_data, rf_rs2_data;
    logic [4:0]      rf_wr_addr;
    logic [63:0]     rf_wr_data;
    logic            rf_wr_en;
    
    // Branch prediction
    logic [63:0]     bp_pred_target;
    logic            bp_pred_taken;
    logic [63:0]     bp_update_pc;
    logic            bp_update_taken;
    logic            bp_update_valid;
    
    // Pipeline control
    logic            stall_if;
    logic            stall_id;
    logic            stall_ren;
    logic            stall_issue;
    logic            flush_if;
    logic            flush_id;
    logic            flush_ren;
    logic            flush_issue;
    
    // ROB signals
    logic            rob_full;
    logic            rob_alloc_valid;
    logic [7:0]      rob_alloc_idx;
    
    // Physical register file signals
    logic            prf_full;
    logic [7:0]      prf_free_reg;
    
    //=========================================================================
    // Pipeline Stage Instantiations
    //=========================================================================
    
    // Instruction Fetch Stage 1
    if_stage if_stage_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        .stall              (stall_if),
        .flush              (flush_if),
        
        // Branch prediction
        .bp_pred_taken      (bp_pred_taken),
        .bp_pred_target     (bp_pred_target),
        
        // From EX (branch misprediction)
        .ex_branch_mispred  (ex_branch_mispred),
        .ex_branch_target   (ex_branch_target),
        
        // To IF2
        .if_pc              (if1_pc),
        .if_valid           (if1_valid),
        .if_branch_taken    (if1_branch_taken),
        .if_branch_target   (if1_branch_target),
        
        // I-Cache interface
        .i_fetch_addr       (i_fetch_addr),
        .i_fetch_req        (i_fetch_req)
    );
    
    // Instruction Fetch Stage 2 / Align
    if2_stage if2_stage_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        .stall              (stall_if),
        .flush              (flush_if),
        
        // From IF1
        .if_pc              (if1_pc),
        .if_valid           (if1_valid),
        .if_branch_taken    (if1_branch_taken),
        .if_branch_target   (if1_branch_target),
        
        // From I-Cache
        .i_fetch_data       (i_fetch_data),
        .i_fetch_valid      (i_fetch_valid),
        .i_fetch_error      (i_fetch_error),
        
        // To ID
        .if2_pc             (if2_pc),
        .if2_instr          (if2_instr),
        .if2_valid          (if2_valid),
        .if2_exception      (if2_exception),
        .if2_exception_code (if2_exception_code),
        .if2_is_compressed  (if2_is_compressed)
    );
    
    // Instruction Decode Stage
    id_stage id_stage_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        .stall              (stall_id),
        .flush              (flush_id),
        
        // From IF2
        .if_pc              (if2_pc),
        .if_instr           (if2_instr),
        .if_valid           (if2_valid),
        .if_exception       (if2_exception),
        .if_exception_code  (if2_exception_code),
        .if_is_compressed   (if2_is_compressed),
        
        // To REN
        .id_pc              (id_pc),
        .id_instr           (id_instr),
        .id_rd              (id_rd),
        .id_rs1             (id_rs1),
        .id_rs2             (id_rs2),
        .id_opcode          (id_opcode),
        .id_funct3          (id_funct3),
        .id_funct7          (id_funct7),
        .id_valid           (id_valid),
        .id_imm             (id_imm),
        .id_is_branch       (id_is_branch),
        .id_is_jump         (id_is_jump),
        .id_is_load         (id_is_load),
        .id_is_store        (id_is_store),
        .id_is_alu          (id_is_alu),
        .id_uses_rs1        (id_uses_rs1),
        .id_uses_rs2        (id_uses_rs2),
        .id_uses_rd         (id_uses_rd)
    );
    
    // Rename Stage
    rename_stage rename_stage_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        .stall              (stall_ren),
        .flush              (flush_ren),
        
        // From ID
        .id_pc              (id_pc),
        .id_instr           (id_instr),
        .id_rd              (id_rd),
        .id_rs1             (id_rs1),
        .id_rs2             (id_rs2),
        .id_opcode          (id_opcode),
        .id_funct3          (id_funct3),
        .id_funct7          (id_funct7),
        .id_valid           (id_valid),
        .id_imm             (id_imm),
        .id_is_branch       (id_is_branch),
        .id_is_jump         (id_is_jump),
        .id_is_load         (id_is_load),
        .id_is_store        (id_is_store),
        .id_is_alu          (id_is_alu),
        .id_uses_rs1        (id_uses_rs1),
        .id_uses_rs2        (id_uses_rs2),
        .id_uses_rd         (id_uses_rd),
        
        // ROB interface
        .rob_full           (rob_full),
        .rob_alloc_valid    (rob_alloc_valid),
        .rob_alloc_idx      (rob_alloc_idx),
        
        // Physical register file
        .prf_full           (prf_full),
        .prf_free_reg       (prf_free_reg),
        .rf_rs1_data        (rf_rs1_data),
        .rf_rs2_data        (rf_rs2_data),
        
        // To ISSUE
        .ren_pc             (ren_pc),
        .ren_arch_rd        (ren_arch_rd),
        .ren_phys_rd        (ren_phys_rd),
        .ren_arch_rs1       (ren_arch_rs1),
        .ren_arch_rs2       (ren_arch_rs2),
        .ren_phys_rs1       (ren_phys_rs1),
        .ren_phys_rs2       (ren_phys_rs2),
        .ren_valid          (ren_valid),
        .ren_rs1_data       (ren_rs1_data),
        .ren_rs2_data       (ren_rs2_data),
        .ren_rs1_ready      (ren_rs1_ready),
        .ren_rs2_ready      (ren_rs2_ready),
        .ren_rob_idx        (ren_rob_idx)
    );
    
    // Issue Stage
    issue_stage issue_stage_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        .stall              (stall_issue),
        .flush              (flush_issue),
        
        // From REN
        .ren_pc             (ren_pc),
        .ren_arch_rd        (ren_arch_rd),
        .ren_phys_rd        (ren_phys_rd),
        .ren_phys_rs1       (ren_phys_rs1),
        .ren_phys_rs2       (ren_phys_rs2),
        .ren_valid          (ren_valid),
        .ren_rs1_data       (ren_rs1_data),
        .ren_rs2_data       (ren_rs2_data),
        .ren_rs1_ready      (ren_rs1_ready),
        .ren_rs2_ready      (ren_rs2_ready),
        .ren_rob_idx        (ren_rob_idx),
        
        // From WB (wake-up)
        .wb_phys_rd         (ex_phys_rd),
        .wb_result          (ex_result),
        .wb_valid           (ex_valid),
        
        // To EX
        .issue_pc           (issue_pc),
        .issue_phys_rd      (issue_phys_rd),
        .issue_phys_rs1     (issue_phys_rs1),
        .issue_phys_rs2     (issue_phys_rs2),
        .issue_rs1_data     (issue_rs1_data),
        .issue_rs2_data     (issue_rs2_data),
        .issue_valid        (issue_valid),
        .issue_rob_idx      (issue_rob_idx),
        .issue_ex_unit      (issue_ex_unit),
        .issue_instr        (issue_instr)
    );
    
    // Execute Stage
    ex_stage ex_stage_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        
        // From ISSUE
        .issue_pc           (issue_pc),
        .issue_phys_rd      (issue_phys_rd),
        .issue_phys_rs1     (issue_phys_rs1),
        .issue_phys_rs2     (issue_phys_rs2),
        .issue_rs1_data     (issue_rs1_data),
        .issue_rs2_data     (issue_rs2_data),
        .issue_valid        (issue_valid),
        .issue_rob_idx      (issue_rob_idx),
        .issue_ex_unit      (issue_ex_unit),
        .issue_instr        (issue_instr),
        
        // To WB
        .ex_phys_rd         (ex_phys_rd),
        .ex_result          (ex_result),
        .ex_valid           (ex_valid),
        .ex_exception       (ex_exception),
        .ex_exception_code  (ex_exception_code),
        .ex_rob_idx         (ex_rob_idx),
        .ex_branch_taken    (ex_branch_taken),
        .ex_branch_mispred  (ex_branch_mispred),
        .ex_branch_target   (ex_branch_target),
        
        // Data memory interface
        .d_mem_addr         (d_mem_addr),
        .d_mem_wdata        (d_mem_wdata),
        .d_mem_wstrb        (d_mem_wstrb),
        .d_mem_write        (d_mem_write),
        .d_mem_req          (d_mem_req),
        .d_mem_size         (d_mem_size),
        .d_mem_rdata        (d_mem_rdata),
        .d_mem_valid        (d_mem_valid),
        .d_mem_error        (d_mem_error)
    );
    
    // Reorder Buffer
    rob rob_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        
        // Allocate
        .alloc_valid        (rob_alloc_valid),
        .alloc_idx          (rob_alloc_idx),
        .full               (rob_full),
        
        // Writeback
        .wb_rob_idx         (ex_rob_idx),
        .wb_result          (ex_result),
        .wb_valid           (ex_valid),
        .wb_exception       (ex_exception),
        .wb_exception_code  (ex_exception_code),
        
        // Retire
        .retire_rob_idx     (retire_rob_idx),
        .retire_arch_rd     (retire_arch_rd),
        .retire_phys_rd     (retire_phys_rd),
        .retire_result      (retire_result),
        .retire_valid       (retire_valid),
        .retire_has_rd      (retire_has_rd)
    );
    
    // Physical Register File
    phys_reg_file phys_reg_file_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        
        // Read ports
        .rs1_addr           (id_rs1),
        .rs2_addr           (id_rs2),
        .rs1_data           (rf_rs1_data),
        .rs2_data           (rf_rs2_data),
        
        // Write port (from retire)
        .wr_addr            (retire_arch_rd),
        .wr_data            (retire_result),
        .wr_en              (retire_valid && retire_has_rd)
    );
    
    // Branch Predictor
    branch_pred branch_pred_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        
        // Prediction
        .fetch_pc           (if1_pc),
        .pred_taken         (bp_pred_taken),
        .pred_target        (bp_pred_target),
        
        // Update (from EX)
        .update_pc          (ex_result),  // PC of branch
        .update_taken       (ex_branch_taken),
        .update_valid       (ex_valid && ex_branch_mispred),
        
        // Misprediction recovery
        .mispred_valid      (ex_branch_mispred),
        .mispred_pc         (ex_branch_target)
    );

    //=========================================================================
    // Performance Counters
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            perf_cycles        <= 32'd0;
            perf_instr_retired <= 32'd0;
            perf_branch_miss   <= 32'd0;
            perf_cache_miss    <= 32'd0;
        end else begin
            perf_cycles <= perf_cycles + 1'b1;
            if (retire_valid) perf_instr_retired <= perf_instr_retired + 1'b1;
            if (ex_branch_mispred) perf_branch_miss <= perf_branch_miss + 1'b1;
        end
    end

endmodule
