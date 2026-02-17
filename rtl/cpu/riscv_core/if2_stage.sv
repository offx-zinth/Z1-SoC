//=============================================================================
// Module: if2_stage
// Description: Instruction Fetch Stage 2 - Instruction alignment and decompression
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module if2_stage (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        flush,
    
    // From IF1
    input  logic [63:0] if_pc,
    input  logic        if_valid,
    input  logic        if_branch_taken,
    input  logic [63:0] if_branch_target,
    
    // From I-Cache
    input  logic [511:0] i_fetch_data,
    input  logic        i_fetch_valid,
    input  logic        i_fetch_error,
    
    // To ID
    output logic [63:0] if2_pc,
    output logic [31:0] if2_instr,
    output logic        if2_valid,
    output logic        if2_exception,
    output logic [3:0]  if2_exception_code,
    output logic        if2_is_compressed
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    logic [63:0]    pc_reg;
    logic [511:0]   cache_line_reg;
    logic           valid_reg;
    logic           error_reg;
    logic [3:0]     instr_offset;
    logic [15:0]    first_halfword;
    logic           is_compressed;
    logic [31:0]    decompressed_instr;
    
    //=========================================================================
    // Pipeline Registers
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc_reg <= 64'd0;
            cache_line_reg <= 512'd0;
            valid_reg <= 1'b0;
            error_reg <= 1'b0;
        end else if (!stall) begin
            if (flush) begin
                valid_reg <= 1'b0;
            end else begin
                pc_reg <= if_pc;
                cache_line_reg <= i_fetch_data;
                valid_reg <= if_valid && i_fetch_valid;
                error_reg <= i_fetch_error;
            end
        end
    end
    
    //=========================================================================
    // Instruction Alignment
    //=========================================================================
    
    // Calculate offset within cache line based on PC
    assign instr_offset = pc_reg[3:0];  // 16-byte aligned fetch, up to 8 halfwords
    
    // Extract first halfword at PC offset
    always_comb begin
        case (instr_offset)
            4'd0:  first_halfword = cache_line_reg[15:0];
            4'd1:  first_halfword = cache_line_reg[31:16];
            4'd2:  first_halfword = cache_line_reg[47:32];
            4'd3:  first_halfword = cache_line_reg[63:48];
            4'd4:  first_halfword = cache_line_reg[79:64];
            4'd5:  first_halfword = cache_line_reg[95:80];
            4'd6:  first_halfword = cache_line_reg[111:96];
            4'd7:  first_halfword = cache_line_reg[127:112];
            default: first_halfword = 16'd0;
        endcase
    end
    
    // Check if instruction is compressed (low bits not 11)
    assign is_compressed = (first_halfword[1:0] != 2'b11);
    
    //=========================================================================
    // RVC Decompression
    //=========================================================================
    
    // Simplified decompressor - expands 16-bit instructions to 32-bit
    always_comb begin
        logic [15:0] instr_c;
        logic [2:0]  funct3;
        logic [4:0]  rd, rs1, rs2;
        
        instr_c = first_halfword;
        funct3 = instr_c[15:13];
        rd = {1'b1, instr_c[11:7]};  // x8-x15 for compressed
        rs1 = {1'b1, instr_c[9:7]};
        rs2 = {1'b1, instr_c[4:2]};
        
        decompressed_instr = 32'd0;  // Default: illegal
        
        case (instr_c[1:0])
            2'b00: begin  // Quadrant 0
                case (funct3)
                    3'b000: begin  // C.ADDI4SPN
                        decompressed_instr = {2'b00, instr_c[10:7], instr_c[12:11], instr_c[5], 
                                              instr_c[6], 2'b00, 5'h02, 3'b000, rs2, 7'b0010000};
                    end
                    3'b010: begin  // C.LW
                        decompressed_instr = {5'b0, instr_c[5], instr_c[12:10], instr_c[6], 
                                              2'b00, rs1, 3'b010, rs2, 7'b0000111};
                    end
                    3'b110: begin  // C.SW
                        decompressed_instr = {5'b0, instr_c[5], instr_c[12:10], instr_c[6],
                                              2'b00, rs1, 3'b010, rs2, 7'b0100011};
                    end
                    default: decompressed_instr = {32{1'b1}};  // Illegal
                endcase
            end
            2'b01: begin  // Quadrant 1
                case (funct3)
                    3'b000: begin  // C.NOP / C.ADDI
                        if (instr_c[11:7] == 5'd0)
                            decompressed_instr = {6'd0, 5'd0, 7'b0010011};  // NOP
                        else
                            decompressed_instr = {{6{instr_c[12]}}, instr_c[12], instr_c[6:2], 
                                                  instr_c[11:7], 3'b000, instr_c[11:7], 7'b0010011};
                    end
                    3'b001: begin  // C.JAL (RV32) / C.ADDIW (RV64)
                        if (instr_c[11:7] == 5'd0)
                            decompressed_instr = {instr_c[12], instr_c[8], instr_c[10:9], 
                                                  instr_c[6], instr_c[7], instr_c[2], instr_c[11],
                                                  instr_c[5:3], 5'd1, 7'b1101111};  // C.JAL
                        else
                            decompressed_instr = {{6{instr_c[12]}}, instr_c[12], instr_c[6:2],
                                                  instr_c[11:7], 3'b000, instr_c[11:7], 7'b0011011};
                    end
                    3'b010: begin  // C.LI
                        decompressed_instr = {{6{instr_c[12]}}, instr_c[12], instr_c[6:2],
                                              instr_c[11:7], 3'b000, instr_c[11:7], 7'b0010011};
                    end
                    3'b011: begin  // C.ADDI16SP / C.LUI
                        if (instr_c[11:7] == 5'd2) begin  // ADDI16SP
                            decompressed_instr = {{6{instr_c[12]}}, instr_c[4:3], instr_c[5], 
                                                  instr_c[2], instr_c[6], 4'b0000, 5'd2, 3'b000,
                                                  5'd2, 7'b0010011};
                        end else begin  // LUI
                            decompressed_instr = {{6{instr_c[12]}}, instr_c[12], instr_c[6:2],
                                                  13'd0, instr_c[11:7], 7'b0110111};
                        end
                    end
                    3'b100: begin  // C.SRLI / C.SRAI / C.ANDI / C.SUB / C.XOR / C.OR / C.AND
                        // Simplified - just handle SUB
                        if (instr_c[11:10] == 2'b11 && instr_c[6:5] == 2'b00)
                            decompressed_instr = {7'b0100000, rs2, rs1, 3'b000, rs1, 7'b0110011};
                        else
                            decompressed_instr = {32{1'b1}};
                    end
                    3'b101: begin  // C.J
                        decompressed_instr = {instr_c[12], instr_c[8], instr_c[10:9], instr_c[6],
                                              instr_c[7], instr_c[2], instr_c[11], instr_c[5:3],
                                              5'd0, 7'b1101111};
                    end
                    3'b110: begin  // C.BEQZ
                        decompressed_instr = {{4{instr_c[12]}}, instr_c[6:5], instr_c[2], 
                                              5'd0, instr_c[11:10], instr_c[4:3], 5'd0, rs1,
                                              3'b000, 7'b1100011};
                    end
                    3'b111: begin  // C.BNEZ
                        decompressed_instr = {{4{instr_c[12]}}, instr_c[6:5], instr_c[2],
                                              5'd0, instr_c[11:10], instr_c[4:3], 5'd0, rs1,
                                              3'b001, 7'b1100011};
                    end
                    default: decompressed_instr = {32{1'b1}};
                endcase
            end
            2'b10: begin  // Quadrant 2
                case (funct3)
                    3'b000: begin  // C.SLLI
                        decompressed_instr = {6'b000000, instr_c[12], instr_c[6:2], instr_c[11:7],
                                              3'b001, instr_c[11:7], 7'b0010011};
                    end
                    3'b010: begin  // C.LWSP
                        decompressed_instr = {4'b0000, instr_c[3:2], instr_c[12], instr_c[6:4],
                                              2'b00, 5'd2, 3'b010, instr_c[11:7], 7'b0000111};
                    end
                    3'b100: begin  // C.MV / C.JR / C.EBREAK / C.JALR / C.ADD
                        if (instr_c[12] == 1'b0 && instr_c[6:2] == 5'd0 && instr_c[11:7] != 5'd0)
                            decompressed_instr = {12'd0, instr_c[11:7], 3'b000, 5'd0, 7'b1100111};  // JR
                        else if (instr_c[12] == 1'b1 && instr_c[11:7] != 5'd0)
                            decompressed_instr = {7'b0000000, instr_c[6:2], instr_c[11:7], 3'b000,
                                                  instr_c[11:7], 7'b0110011};  // ADD
                        else
                            decompressed_instr = {32{1'b1}};
                    end
                    3'b110: begin  // C.SWSP
                        decompressed_instr = {4'b0000, instr_c[8:7], instr_c[12], instr_c[6:2],
                                              2'b00, 5'd2, 3'b010, instr_c[11:7], 7'b0100011};
                    end
                    default: decompressed_instr = {32{1'b1}};
                endcase
            end
            default: decompressed_instr = {32{1'b1}};
        endcase
    end
    
    //=========================================================================
    // Output Selection
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if2_pc <= 64'd0;
            if2_instr <= 32'd0;
            if2_valid <= 1'b0;
            if2_exception <= 1'b0;
            if2_exception_code <= 4'd0;
            if2_is_compressed <= 1'b0;
        end else if (!stall) begin
            if (flush) begin
                if2_valid <= 1'b0;
            end else begin
                if2_pc <= pc_reg;
                if2_is_compressed <= is_compressed;
                
                if (is_compressed) begin
                    if2_instr <= decompressed_instr;
                end else begin
                    // 32-bit instruction - need to get full instruction
                    case (instr_offset)
                        4'd0:  if2_instr = cache_line_reg[31:0];
                        4'd1:  if2_instr = cache_line_reg[47:16];
                        4'd2:  if2_instr = cache_line_reg[63:32];
                        4'd3:  if2_instr = cache_line_reg[79:48];
                        4'd4:  if2_instr = cache_line_reg[95:64];
                        4'd5:  if2_instr = cache_line_reg[111:80];
                        4'd6:  if2_instr = cache_line_reg[127:96];
                        default: if2_instr = 32'd0;
                    endcase
                end
                
                if2_valid <= valid_reg;
                if2_exception <= error_reg;
                if2_exception_code <= error_reg ? 4'd1 : 4'd0;  // Instruction access fault
            end
        end
    end

endmodule
