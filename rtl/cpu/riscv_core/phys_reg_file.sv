//=============================================================================
// Module: phys_reg_file
// Description: Physical Register File - 384-entry register file with 2 read, 1 write
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module phys_reg_file #(
    parameter int NUM_REGS = 384,
    parameter int DATA_WIDTH = 64
)(
    input  logic                        clk,
    input  logic                        rst_n,
    
    // Read port 1
    input  logic [4:0]                  rs1_addr,
    output logic [DATA_WIDTH-1:0]       rs1_data,
    
    // Read port 2
    input  logic [4:0]                  rs2_addr,
    output logic [DATA_WIDTH-1:0]       rs2_data,
    
    // Write port
    input  logic [4:0]                  wr_addr,
    input  logic [DATA_WIDTH-1:0]       wr_data,
    input  logic                        wr_en
);

    localparam int ADDR_WIDTH = $clog2(NUM_REGS);

    //=========================================================================
    // Register Array
    //=========================================================================
    logic [DATA_WIDTH-1:0] registers [NUM_REGS];
    
    //=========================================================================
    // Initialize x0 to zero
    //=========================================================================
    integer i;
    initial begin
        for (i = 0; i < NUM_REGS; i = i + 1) begin
            registers[i] = {DATA_WIDTH{1'b0}};
        end
    end
    
    //=========================================================================
    // Write Logic
    //=========================================================================
    always_ff @(posedge clk) begin
        if (wr_en && wr_addr != 5'd0) begin
            registers[wr_addr] <= wr_data;
        end
    end
    
    //=========================================================================
    // Read Logic (Asynchronous for timing)
    //=========================================================================
    // Note: For synthesis, this would be replaced with SRAM or register array
    // depending on target technology
    
    assign rs1_data = (rs1_addr == 5'd0) ? {DATA_WIDTH{1'b0}} : registers[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? {DATA_WIDTH{1'b0}} : registers[rs2_addr];
    
    //=========================================================================
    // Assertions
    //=========================================================================
    `ifndef SYNTHESIS
    // Ensure x0 always reads zero
    assert property (@(posedge clk) rs1_addr == 5'd0 |-> rs1_data == {DATA_WIDTH{1'b0}});
    assert property (@(posedge clk) rs2_addr == 5'd0 |-> rs2_data == {DATA_WIDTH{1'b0}});
    `endif

endmodule
