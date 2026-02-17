//=============================================================================
// Module: ex_stage
// Description: Execute Stage - ALU, Branch, Load/Store execution units
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module ex_stage (
    input  logic        clk,
    input  logic        rst_n,
    
    // From ISSUE
    input  logic [63:0] issue_pc,
    input  logic [7:0]  issue_phys_rd,
    input  logic [7:0]  issue_phys_rs1,
    input  logic [7:0]  issue_phys_rs2,
    input  logic [63:0] issue_rs1_data,
    input  logic [63:0] issue_rs2_data,
    input  logic        issue_valid,
    input  logic [7:0]  issue_rob_idx,
    input  logic [3:0]  issue_ex_unit,
    input  logic [31:0] issue_instr,
    
    // To WB
    output logic [7:0]  ex_phys_rd,
    output logic [63:0] ex_result,
    output logic        ex_valid,
    output logic        ex_exception,
    output logic [3:0]  ex_exception_code,
    output logic [7:0]  ex_rob_idx,
    output logic        ex_branch_taken,
    output logic        ex_branch_mispred,
    output logic [63:0] ex_branch_target,
    
    // Data memory interface
    output logic [47:0] d_mem_addr,
    output logic [63:0] d_mem_wdata,
    output logic [7:0]  d_mem_wstrb,
    output logic        d_mem_write,
    output logic        d_mem_req,
    output logic [2:0]  d_mem_size,
    input  logic [63:0] d_mem_rdata,
    input  logic        d_mem_valid,
    input  logic        d_mem_error
);

    //=========================================================================
    // Instruction Decode
    //=========================================================================
    logic [6:0]  opcode;
    logic [2:0]  funct3;
    logic [6:0]  funct7;
    logic [4:0]  rd, rs1, rs2;
    logic [31:0] imm;
    
    assign opcode = issue_instr[6:0];
    assign rd     = issue_instr[11:7];
    assign funct3 = issue_instr[14:12];
    assign rs1    = issue_instr[19:15];
    assign rs2    = issue_instr[24:20];
    assign funct7 = issue_instr[31:25];
    assign imm    = {{20{issue_instr[31]}}, issue_instr[31:20]};
    
    //=========================================================================
    // ALU
    //=========================================================================
    logic [63:0] alu_op1;
    logic [63:0] alu_op2;
    logic [63:0] alu_result;
    
    // Operand selection
    assign alu_op1 = issue_rs1_data;
    assign alu_op2 = (opcode == `OPCODE_OP_IMM || opcode == `OPCODE_OP_IMM_32 ||
                      opcode == `OPCODE_LOAD || opcode == `OPCODE_JALR) ? 
                     {{52{imm[11]}}, imm[11:0]} : issue_rs2_data;
    
    // ALU operations
    always_comb begin
        alu_result = 64'd0;
        
        case (opcode)
            `OPCODE_OP, `OPCODE_OP_IMM: begin
                case (funct3)
                    3'b000: alu_result = alu_op1 + alu_op2;  // ADD/ADDI
                    3'b001: alu_result = alu_op1 << alu_op2[5:0];  // SLL/SLLI
                    3'b010: alu_result = {63'd0, ($signed(alu_op1) < $signed(alu_op2))};  // SLT/SLTI
                    3'b011: alu_result = {63'd0, (alu_op1 < alu_op2)};  // SLTU/SLTIU
                    3'b100: alu_result = alu_op1 ^ alu_op2;  // XOR/XORI
                    3'b101: begin
                        if (funct7[5]) alu_result = alu_op1 >>> alu_op2[5:0];  // SRA/SRAI
                        else alu_result = alu_op1 >> alu_op2[5:0];  // SRL/SRLI
                    end
                    3'b110: alu_result = alu_op1 | alu_op2;  // OR/ORI
                    3'b111: alu_result = alu_op1 & alu_op2;  // AND/ANDI
                endcase
            end
            
            `OPCODE_LUI: alu_result = imm;
            `OPCODE_AUIPC: alu_result = issue_pc + imm;
            
            default: alu_result = 64'd0;
        endcase
    end
    
    //=========================================================================
    // Branch Unit
    //=========================================================================
    logic branch_cond;
    logic [63:0] branch_target;
    
    always_comb begin
        branch_cond = 1'b0;
        
        case (funct3)
            3'b000: branch_cond = (issue_rs1_data == issue_rs2_data);  // BEQ
            3'b001: branch_cond = (issue_rs1_data != issue_rs2_data);  // BNE
            3'b100: branch_cond = ($signed(issue_rs1_data) < $signed(issue_rs2_data));  // BLT
            3'b101: branch_cond = ($signed(issue_rs1_data) >= $signed(issue_rs2_data));  // BGE
            3'b110: branch_cond = (issue_rs1_data < issue_rs2_data);  // BLTU
            3'b111: branch_cond = (issue_rs1_data >= issue_rs2_data);  // BGEU
        endcase
    end
    
    // Branch target calculation
    logic [31:0] b_imm;
    assign b_imm = {{19{issue_instr[31]}}, issue_instr[31], issue_instr[7], 
                    issue_instr[30:25], issue_instr[11:8], 1'b0};
    assign branch_target = issue_pc + {{51{b_imm[12]}}, b_imm};
    
    //=========================================================================
    // Jump Unit
    //=========================================================================
    logic [63:0] jump_target;
    logic [31:0] j_imm;
    
    assign j_imm = {{11{issue_instr[31]}}, issue_instr[31], issue_instr[19:12],
                    issue_instr[20], issue_instr[30:21], 1'b0};
    assign jump_target = (opcode == `OPCODE_JAL) ? 
                         (issue_pc + {{51{j_imm[12]}}, j_imm}) :
                         (issue_rs1_data + {{52{imm[11]}}, imm[11:0]});
    
    //=========================================================================
    // Load/Store Unit
    //=========================================================================
    logic [63:0] mem_addr;
    logic [63:0] mem_wdata_aligned;
    logic [7:0]  mem_wstrb_aligned;
    
    assign mem_addr = issue_rs1_data + {{52{imm[11]}}, imm[11:0]};
    
    // Store data alignment
    always_comb begin
        mem_wstrb_aligned = 8'd0;
        mem_wdata_aligned = 64'd0;
        
        case (funct3)
            3'b000: begin  // SB
                case (mem_addr[2:0])
                    3'd0: begin mem_wstrb_aligned = 8'h01; mem_wdata_aligned = {8{issue_rs2_data[7:0]}}; end
                    3'd1: begin mem_wstrb_aligned = 8'h02; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 8; end
                    3'd2: begin mem_wstrb_aligned = 8'h04; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 16; end
                    3'd3: begin mem_wstrb_aligned = 8'h08; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 24; end
                    3'd4: begin mem_wstrb_aligned = 8'h10; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 32; end
                    3'd5: begin mem_wstrb_aligned = 8'h20; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 40; end
                    3'd6: begin mem_wstrb_aligned = 8'h40; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 48; end
                    3'd7: begin mem_wstrb_aligned = 8'h80; mem_wdata_aligned = {8{issue_rs2_data[7:0]}} << 56; end
                endcase
            end
            3'b001: begin  // SH
                case (mem_addr[2:0])
                    3'd0: begin mem_wstrb_aligned = 8'h03; mem_wdata_aligned = {4{issue_rs2_data[15:0]}}; end
                    3'd1: begin mem_wstrb_aligned = 8'h06; mem_wdata_aligned = {4{issue_rs2_data[15:0]}} << 8; end
                    3'd2: begin mem_wstrb_aligned = 8'h0C; mem_wdata_aligned = {4{issue_rs2_data[15:0]}} << 16; end
                    3'd3: begin mem_wstrb_aligned = 8'h18; mem_wdata_aligned = {4{issue_rs2_data[15:0]}} << 24; end
                    3'd4: begin mem_wstrb_aligned = 8'h30; mem_wdata_aligned = {4{issue_rs2_data[15:0]}} << 32; end
                    3'd5: begin mem_wstrb_aligned = 8'h60; mem_wdata_aligned = {4{issue_rs2_data[15:0]}} << 40; end
                    3'd6: begin mem_wstrb_aligned = 8'hC0; mem_wdata_aligned = {4{issue_rs2_data[15:0]}} << 48; end
                endcase
            end
            3'b010: begin  // SW
                case (mem_addr[2:0])
                    3'd0: begin mem_wstrb_aligned = 8'h0F; mem_wdata_aligned = {2{issue_rs2_data[31:0]}}; end
                    3'd1: begin mem_wstrb_aligned = 8'h1E; mem_wdata_aligned = {2{issue_rs2_data[31:0]}} << 8; end
                    3'd2: begin mem_wstrb_aligned = 8'h3C; mem_wdata_aligned = {2{issue_rs2_data[31:0]}} << 16; end
                    3'd3: begin mem_wstrb_aligned = 8'h78; mem_wdata_aligned = {2{issue_rs2_data[31:0]}} << 24; end
                    3'd4: begin mem_wstrb_aligned = 8'hF0; mem_wdata_aligned = {2{issue_rs2_data[31:0]}} << 32; end
                    3'd5: begin mem_wstrb_aligned = 8'hE1; mem_wdata_aligned = {2{issue_rs2_data[31:0]}} << 40; end
                endcase
            end
            3'b011: begin  // SD
                mem_wstrb_aligned = 8'hFF;
                mem_wdata_aligned = issue_rs2_data;
            end
            default: begin
                mem_wstrb_aligned = 8'hFF;
                mem_wdata_aligned = issue_rs2_data;
            end
        endcase
    end
    
    //=========================================================================
    // Result Selection
    //=========================================================================
    logic [63:0] result;
    logic        is_branch_op;
    logic        is_jump_op;
    logic        is_load_op;
    logic        is_store_op;
    logic        branch_taken;
    
    assign is_branch_op = (opcode == `OPCODE_BRANCH);
    assign is_jump_op   = (opcode == `OPCODE_JAL || opcode == `OPCODE_JALR);
    assign is_load_op   = (opcode == `OPCODE_LOAD);
    assign is_store_op  = (opcode == `OPCODE_STORE);
    
    always_comb begin
        result = alu_result;
        branch_taken = 1'b0;
        
        if (is_branch_op) begin
            branch_taken = branch_cond;
            result = issue_pc + 4;  // For prediction update
        end else if (is_jump_op) begin
            branch_taken = 1'b1;
            result = issue_pc + 4;  // Return address
        end else if (is_load_op && d_mem_valid) begin
            // Load data from memory
            case (funct3)
                3'b000: result = {{56{d_mem_rdata[7]}}, d_mem_rdata[7:0]};  // LB
                3'b001: result = {{48{d_mem_rdata[15]}}, d_mem_rdata[15:0]};  // LH
                3'b010: result = {{32{d_mem_rdata[31]}}, d_mem_rdata[31:0]};  // LW
                3'b011: result = d_mem_rdata;  // LD
                3'b100: result = {56'd0, d_mem_rdata[7:0]};  // LBU
                3'b101: result = {48'd0, d_mem_rdata[15:0]};  // LHU
                3'b110: result = {32'd0, d_mem_rdata[31:0]};  // LWU
                default: result = d_mem_rdata;
            endcase
        end
    end
    
    //=========================================================================
    // Memory Interface
    //=========================================================================
    assign d_mem_addr  = mem_addr;
    assign d_mem_wdata = mem_wdata_aligned;
    assign d_mem_wstrb = mem_wstrb_aligned;
    assign d_mem_write = is_store_op && issue_valid;
    assign d_mem_req   = (is_load_op || is_store_op) && issue_valid;
    assign d_mem_size  = funct3[1:0];
    
    //=========================================================================
    // Output Registration
    //=========================================================================
    
    // Pipeline for load latency
    logic [7:0]  phys_rd_pipe;
    logic [7:0]  rob_idx_pipe;
    logic        valid_pipe;
    logic        is_load_pipe;
    logic [2:0]  load_funct3_pipe;
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phys_rd_pipe     <= 8'd0;
            rob_idx_pipe     <= 8'd0;
            valid_pipe       <= 1'b0;
            is_load_pipe     <= 1'b0;
            load_funct3_pipe <= 3'd0;
        end else begin
            phys_rd_pipe     <= issue_phys_rd;
            rob_idx_pipe     <= issue_rob_idx;
            valid_pipe       <= issue_valid;
            is_load_pipe     <= is_load_op;
            load_funct3_pipe <= funct3;
        end
    end
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_phys_rd        <= 8'd0;
            ex_result         <= 64'd0;
            ex_valid          <= 1'b0;
            ex_exception      <= 1'b0;
            ex_exception_code <= 4'd0;
            ex_rob_idx        <= 8'd0;
            ex_branch_taken   <= 1'b0;
            ex_branch_mispred <= 1'b0;
            ex_branch_target  <= 64'd0;
        end else begin
            ex_phys_rd        <= issue_phys_rd;
            ex_rob_idx        <= issue_rob_idx;
            ex_branch_taken   <= branch_taken;
            
            if (is_branch_op || is_jump_op) begin
                ex_branch_mispred <= 1'b0;  // Simplified - compare with prediction
                ex_branch_target  <= (is_branch_op && branch_cond) ? branch_target :
                                     (is_jump_op) ? jump_target : 64'd0;
            end else begin
                ex_branch_mispred <= 1'b0;
                ex_branch_target  <= 64'd0;
            end
            
            if (is_load_op) begin
                ex_valid <= d_mem_valid;
                ex_result <= result;
            end else begin
                ex_valid <= issue_valid;
                ex_result <= result;
            end
            
            ex_exception <= d_mem_error;
            ex_exception_code <= d_mem_error ? 4'd5 : 4'd0;
        end
    end

endmodule
