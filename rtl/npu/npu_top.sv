//=============================================================================
// Module: npu_top
// Description: Neural Processing Unit Top Level - 96 TOPS INT8
// Version: 1.0
// 
// Architecture:
// - 4x Tensor Cores (24 TOPS each @ 1GHz)
// - 16MB local SRAM (4MB per TC)
// - RISC-V RV32IMA control processor
// - DMA engine for data movement
// - Supports: INT8, INT16, FP16, BF16
//=============================================================================

`include "soc_defines.vh"

module npu_top #(
    parameter int NPU_ID = 0
)(
    input  logic        clk,
    input  logic        rst_n,
    
    // AXI Slave interface (control registers)
    input  logic [7:0]  s_axi_awid,
    input  logic [47:0] s_axi_awaddr,
    input  logic [7:0]  s_axi_awlen,
    input  logic [2:0]  s_axi_awsize,
    input  logic [1:0]  s_axi_awburst,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,
    
    input  logic [63:0] s_axi_wdata,
    input  logic [7:0]  s_axi_wstrb,
    input  logic        s_axi_wlast,
    input  logic        s_axi_wvalid,
    output logic        s_axi_wready,
    
    output logic [7:0]  s_axi_bid,
    output logic [1:0]  s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,
    
    input  logic [7:0]  s_axi_arid,
    input  logic [47:0] s_axi_araddr,
    input  logic [7:0]  s_axi_arlen,
    input  logic [2:0]  s_axi_arsize,
    input  logic [1:0]  s_axi_arburst,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,
    
    output logic [7:0]  s_axi_rid,
    output logic [63:0] s_axi_rdata,
    output logic [1:0]  s_axi_rresp,
    output logic        s_axi_rlast,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready,
    
    // AXI Master interface (memory access)
    output logic [7:0]  m_axi_awid,
    output logic [47:0] m_axi_awaddr,
    output logic [7:0]  m_axi_awlen,
    output logic [2:0]  m_axi_awsize,
    output logic [1:0]  m_axi_awburst,
    output logic        m_axi_awvalid,
    input  logic        m_axi_awready,
    
    output logic [511:0] m_axi_wdata,
    output logic [63:0]  m_axi_wstrb,
    output logic         m_axi_wlast,
    output logic         m_axi_wvalid,
    input  logic         m_axi_wready,
    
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
    input  logic [511:0] m_axi_rdata,
    input  logic [1:0]  m_axi_rresp,
    input  logic        m_axi_rlast,
    input  logic        m_axi_rvalid,
    output logic        m_axi_rready,
    
    // Interrupt
    output logic        irq_done,
    output logic        irq_error
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // Control processor interface
    logic [31:0]    ctrl_pc;
    logic [31:0]    ctrl_instr;
    logic           ctrl_valid;
    logic [31:0]    ctrl_addr;
    logic [31:0]    ctrl_wdata;
    logic [3:0]     ctrl_wstrb;
    logic           ctrl_write;
    logic           ctrl_req;
    logic [31:0]    ctrl_rdata;
    logic           ctrl_ack;
    
    // Tensor core interfaces
    logic [3:0]     tc_start;
    logic [3:0]     tc_busy;
    logic [3:0]     tc_done;
    
    // Tensor configuration per core
    logic [15:0]    tc_m_dim [4];
    logic [15:0]    tc_n_dim [4];
    logic [15:0]    tc_k_dim [4];
    logic [2:0]     tc_data_type [4];
    logic           tc_accumulate [4];
    
    // Memory interfaces to tensor cores
    logic [47:0]    tc_mem_addr [4];
    logic [511:0]   tc_mem_wdata [4];
    logic [63:0]    tc_mem_wstrb [4];
    logic           tc_mem_write [4];
    logic           tc_mem_valid [4];
    logic [511:0]   tc_mem_rdata [4];
    logic           tc_mem_ready [4];
    
    // DMA interface
    logic [47:0]    dma_src_addr;
    logic [47:0]    dma_dst_addr;
    logic [31:0]    dma_length;
    logic           dma_start;
    logic           dma_done;
    logic           dma_busy;
    
    // Control registers
    logic [31:0]    npu_cmd_reg;
    logic [31:0]    npu_status_reg;
    logic [31:0]    npu_config_reg [16];
    
    //=========================================================================
    // Control Register Interface
    //=========================================================================
    
    // Simplified register read/write
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            npu_cmd_reg <= 32'd0;
            for (int i = 0; i < 16; i++) begin
                npu_config_reg[i] <= 32'd0;
            end
        end else begin
            // Register writes from AXI slave
            if (s_axi_awvalid && s_axi_wvalid) begin
                case (s_axi_awaddr[7:0])
                    8'h00: npu_cmd_reg <= s_axi_wdata;
                    8'h10: npu_config_reg[0] <= s_axi_wdata;  // M dimension
                    8'h14: npu_config_reg[1] <= s_axi_wdata;  // N dimension
                    8'h18: npu_config_reg[2] <= s_axi_wdata;  // K dimension
                    8'h1C: npu_config_reg[3] <= s_axi_wdata;  // Data type
                    8'h20: dma_src_addr[31:0] <= s_axi_wdata;
                    8'h24: dma_src_addr[47:32] <= s_axi_wdata[15:0];
                    8'h28: dma_dst_addr[31:0] <= s_axi_wdata;
                    8'h2C: dma_dst_addr[47:32] <= s_axi_wdata[15:0];
                    8'h30: dma_length <= s_axi_wdata;
                    default: ;
                endcase
            end
        end
    end
    
    // Status register
    always_comb begin
        npu_status_reg = 32'd0;
        npu_status_reg[0] = |tc_busy;      // Any busy
        npu_status_reg[1] = &tc_done;      // All done
        npu_status_reg[4] = dma_busy;      // DMA busy
    end
    
    //=========================================================================
    // Tensor Core Instances
    //=========================================================================
    
    generate
        for (genvar tc = 0; tc < 4; tc++) begin : gen_tensor_cores
            tensor_core #(
                .TC_ID(tc)
            ) tensor_core_inst (
                .clk            (clk),
                .rst_n          (rst_n),
                
                // Control
                .start          (tc_start[tc]),
                .busy           (tc_busy[tc]),
                .done           (tc_done[tc]),
                
                // Configuration
                .m_dim          (tc_m_dim[tc]),
                .n_dim          (tc_n_dim[tc]),
                .k_dim          (tc_k_dim[tc]),
                .data_type      (tc_data_type[tc]),
                .accumulate     (tc_accumulate[tc]),
                
                // Memory interface
                .mem_addr       (tc_mem_addr[tc]),
                .mem_wdata      (tc_mem_wdata[tc]),
                .mem_wstrb      (tc_mem_wstrb[tc]),
                .mem_write      (tc_mem_write[tc]),
                .mem_valid      (tc_mem_valid[tc]),
                .mem_rdata      (tc_mem_rdata[tc]),
                .mem_ready      (tc_mem_ready[tc])
            );
        end
    endgenerate
    
    //=========================================================================
    // DMA Engine
    //=========================================================================
    
    npu_dma npu_dma_inst (
        .clk            (clk),
        .rst_n          (rst_n),
        
        // Control
        .src_addr       (dma_src_addr),
        .dst_addr       (dma_dst_addr),
        .length         (dma_length),
        .start          (dma_start),
        .done           (dma_done),
        .busy           (dma_busy),
        
        // AXI Master
        .m_axi_awid     (m_axi_awid),
        .m_axi_awaddr   (m_axi_awaddr),
        .m_axi_awlen    (m_axi_awlen),
        .m_axi_awsize   (m_axi_awsize),
        .m_axi_awburst  (m_axi_awburst),
        .m_axi_awvalid  (m_axi_awvalid),
        .m_axi_awready  (m_axi_awready),
        
        .m_axi_wdata    (m_axi_wdata),
        .m_axi_wstrb    (m_axi_wstrb),
        .m_axi_wlast    (m_axi_wlast),
        .m_axi_wvalid   (m_axi_wvalid),
        .m_axi_wready   (m_axi_wready),
        
        .m_axi_bid      (m_axi_bid),
        .m_axi_bresp    (m_axi_bresp),
        .m_axi_bvalid   (m_axi_bvalid),
        .m_axi_bready   (m_axi_bready),
        
        .m_axi_arid     (m_axi_arid),
        .m_axi_araddr   (m_axi_araddr),
        .m_axi_arlen    (m_axi_arlen),
        .m_axi_arsize   (m_axi_arsize),
        .m_axi_arburst  (m_axi_arburst),
        .m_axi_arvalid  (m_axi_arvalid),
        .m_axi_arready  (m_axi_arready),
        
        .m_axi_rid      (m_axi_rid),
        .m_axi_rdata    (m_axi_rdata),
        .m_axi_rresp    (m_axi_rresp),
        .m_axi_rlast    (m_axi_rlast),
        .m_axi_rvalid   (m_axi_rvalid),
        .m_axi_rready   (m_axi_rready)
    );

    //=========================================================================
    // Interrupt Generation
    //=========================================================================
    
    assign irq_done = &tc_done;
    assign irq_error = 1'b0;  // No error in this simplified version

    //=========================================================================
    // AXI Slave Interface
    //=========================================================================
    
    // Simplified - just acknowledge all transactions
    assign s_axi_awready = 1'b1;
    assign s_axi_wready = 1'b1;
    assign s_axi_bid = s_axi_awid;
    assign s_axi_bresp = 2'b00;  // OKAY
    assign s_axi_bvalid = s_axi_bready && s_axi_wvalid && s_axi_wlast;
    
    assign s_axi_arready = 1'b1;
    assign s_axi_rid = s_axi_arid;
    assign s_axi_rresp = 2'b00;
    assign s_axi_rlast = 1'b1;
    assign s_axi_rvalid = s_axi_arvalid;
    
    // Read data multiplexer
    always_comb begin
        s_axi_rdata = 64'd0;
        case (s_axi_araddr[7:0])
            8'h00: s_axi_rdata = {32'd0, npu_cmd_reg};
            8'h04: s_axi_rdata = {32'd0, npu_status_reg};
            8'h10: s_axi_rdata = {32'd0, npu_config_reg[0]};
            8'h14: s_axi_rdata = {32'd0, npu_config_reg[1]};
            8'h18: s_axi_rdata = {32'd0, npu_config_reg[2]};
            8'h1C: s_axi_rdata = {32'd0, npu_config_reg[3]};
            default: s_axi_rdata = 64'd0;
        endcase
    end

endmodule
