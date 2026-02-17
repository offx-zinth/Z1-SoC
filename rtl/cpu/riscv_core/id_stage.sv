//=============================================================================
// Module: id_stage
// Description: Instruction Decode Stage - Decodes RISC-V instructions
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module id_stage (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        flush,
    
    // From IF2
    input  logic [63:0] if_pc,
    input  logic [31:0] if_instr,
    input  logic        if_valid,
    input  logic        if_exception,
    input  logic [3:0]  if_exception_code,
    input  logic        if_is_compressed,
    
    // To REN
    output logic [63:0] id_pc,
    output logic [31:0] id_instr,
    output logic [4:0]  id_rd,
    output logic [4:0]  id_rs1,
    output logic [4:0]  id_rs2,
    output logic [6:0]  id_opcode,
    output logic [2:0]  id_funct3,
    output logic [6:0]  id_funct7,
    output logic        id_valid,
    output logic [31:0] id_imm,
    output logic        id_is_branch,
    output logic        id_is_jump,
    output logic        id_is_load,
    output logic        id_is_store,
    output logic        id_is_alu,
    output logic        id_uses_rs1,
    output logic        id_uses_rs2,
    output logic        id_uses_rd
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    logic [6:0]  opcode;
    logic [2:0]  funct3;
    logic [6:0]  funct7;
    logic [4:0]  rd, rs1, rs2;
    logic [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;
    logic        is_branch, is_jump, is_load, is_store, is_alu;
    logic        uses_rs1, uses_rs2, uses_rd;
    
    //=========================================================================
    // Instruction Decode
    //=========================================================================
    
    // Extract fields
    assign opcode = if_instr[6:0];
    assign rd     = if_instr[11:7];
    assign funct3 = if_instr[14:12];
    assign rs1    = if_instr[19:15];
    assign rs2    = if_instr[24:20];
    assign funct7 = if_instr[31:25];
    
    // Immediate generation
    assign imm_i = {{20{if_instr[31]}}, if_instr[31:20]};
    assign imm_s = {{20{if_instr[31]}}, if_instr[31:25], if_instr[11:7]};
    assign imm_b = {{19{if_instr[31]}}, if_instr[31], if_instr[7], if_instr[30:25], 
                    if_instr[11:8], 1'b0};
    assign imm_u = {if_instr[31:12], 12'd0};
    assign imm_j = {{11{if_instr[31]}}, if_instr[31], if_instr[19:12], if_instr[20],
                    if_instr[30:21], 1'b0};

    //=========================================================================
    // Instruction Classification
    //=========================================================================
    
    always_comb begin
        // Default values
        is_branch = 1'b0;
        is_jump   = 1'b0;
        is_load   = 1'b0;
        is_store  = 1'b0;
        is_alu    = 1'b0;
        uses_rs1  = 1'b0;
        uses_rs2  = 1'b0;
        uses_rd   = 1'b0;
        id_imm    = 32'd0;
        
        case (opcode)
            `OPCODE_LUI: begin
                uses_rd = 1'b1;
                id_imm = imm_u;
                is_alu = 1'b1;
            end
            
            `OPCODE_AUIPC: begin
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;  // PC as source
                id_imm = imm_u;
                is_alu = 1'b1;
            end
            
            `OPCODE_JAL: begin
                uses_rd = 1'b1;
                is_jump = 1'b1;
                id_imm = imm_j;
            end
            
            `OPCODE_JALR: begin
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                is_jump = 1'b1;
                id_imm = imm_i;
            end
            
            `OPCODE_BRANCH: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
                is_branch = 1'b1;
                id_imm = imm_b;
            end
            
            `OPCODE_LOAD: begin
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                is_load = 1'b1;
                id_imm = imm_i;
            end
            
            `OPCODE_STORE: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
                is_store = 1'b1;
                id_imm = imm_s;
            end
            
            `OPCODE_OP_IMM: begin
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                is_alu = 1'b1;
                id_imm = imm_i;
            end
            
            `OPCODE_OP: begin
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
                is_alu = 1'b1;
            end
            
            `OPCODE_OP_IMM_32: begin  // RV64I
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                is_alu = 1'b1;
                id_imm = imm_i;
            end
            
            `OPCODE_OP_32: begin  // RV64I
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
                is_alu = 1'b1;
            end
            
            `OPCODE_SYSTEM: begin
                uses_rs1 = (funct3 != 3'b000);  // ECALL/EBREAK don't use rs1
                uses_rd = (funct3 != 3'b000);   // CSR instructions use rd
                id_imm = imm_i;
            end
            
            `OPCODE_AMO: begin  // Atomic
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end
            
            `OPCODE_LOAD_FP: begin  // FP load
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                is_load = 1'b1;
                id_imm = imm_i;
            end
            
            `OPCODE_STORE_FP: begin  // FP store
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
                is_store = 1'b1;
                id_imm = imm_s;
            end
            
            `OPCODE_OP_FP: begin  // FP operations
                uses_rd = 1'b1;
                uses_rs1 = 1'b1;
                uses_rs2 = (funct7[6:3] != 4'b0000);  // Some FP ops don't use rs2
            end
            
            default: begin
                // Unknown opcode - will cause illegal instruction exception
            end
        endcase
    end

    //=========================================================================
    // Pipeline Register
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_pc        <= 64'd0;
            id_instr     <= 32'd0;
            id_rd        <= 5'd0;
            id_rs1       <= 5'd0;
            id_rs2       <= 5'd0;
            id_opcode    <= 7'd0;
            id_funct3    <= 3'd0;
            id_funct7    <= 7'd0;
            id_valid     <= 1'b0;
            id_is_branch <= 1'b0;
            id_is_jump   <= 1'b0;
            id_is_load   <= 1'b0;
            id_is_store  <= 1'b0;
            id_is_alu    <= 1'b0;
            id_uses_rs1  <= 1'b0;
            id_uses_rs2  <= 1'b0;
            id_uses_rd   <= 1'b0;
        end else if (!stall) begin
            if (flush) begin
                id_valid <= 1'b0;
            end else begin
                id_pc        <= if_pc;
                id_instr     <= if_instr;
                id_rd        <= rd;
                id_rs1       <= rs1;
                id_rs2       <= rs2;
                id_opcode    <= opcode;
                id_funct3    <= funct3;
                id_funct7    <= funct7;
                id_valid     <= if_valid && !if_exception;
                id_is_branch <= is_branch;
                id_is_jump   <= is_jump;
                id_is_load   <= is_load;
                id_is_store  <= is_store;
                id_is_alu    <= is_alu;
                id_uses_rs1  <= uses_rs1;
                id_uses_rs2  <= uses_rs2;
                id_uses_rd   <= uses_rd;
            end
        end
    end

endmodule
