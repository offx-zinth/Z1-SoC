//=============================================================================
// Module: dnpu_top
// Description: Deep Neural Processing Unit Top Level - 192 TOPS INT8
// Version: 1.0
// 
// Architecture:
// - 8x Deep Learning Engines (24 TOPS each @ 1GHz)
// - 32MB local SRAM (4MB per DLE + 8MB KV-Cache)
// - Transformer acceleration unit
// - Sparse computing support (2:4 structured sparsity)
// - RISC-V RV64GC control processor
//=============================================================================

`include "soc_defines.vh"

module dnpu_top #(
    parameter int DNPU_ID = 0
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
    
    // AXI Master interface (memory access) - wide bus for high bandwidth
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
    
    // Interrupts
    output logic        irq_done,
    output logic        irq_error
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // DLE interfaces
    logic [7:0]     dle_start;
    logic [7:0]     dle_busy;
    logic [7:0]     dle_done;
    
    // Attention unit interface
    logic           attention_start;
    logic           attention_busy;
    logic           attention_done;
    logic [9:0]     attention_num_heads;
    logic [15:0]    attention_head_dim;
    logic [15:0]    attention_seq_len_q;
    logic [15:0]    attention_seq_len_kv;
    
    // KV-Cache interface
    logic [47:0]    kv_cache_addr;
    logic [511:0]   kv_cache_wdata;
    logic [63:0]    kv_cache_wstrb;
    logic           kv_cache_write;
    logic           kv_cache_valid;
    logic [511:0]   kv_cache_rdata;
    logic           kv_cache_ready;
    
    // Control registers
    logic [31:0]    dnpu_cmd_reg;
    logic [31:0]    dnpu_status_reg;
    logic [31:0]    dnpu_config_reg [32];
    logic [63:0]    dnpu_perf_reg [8];
    
    // DMA
    logic [47:0]    dma_src_addr;
    logic [47:0]    dma_dst_addr;
    logic [31:0]    dma_length;
    logic           dma_start;
    logic           dma_done;
    logic           dma_busy;
    
    //=========================================================================
    // Control Register Interface
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dnpu_cmd_reg <= 32'd0;
            for (int i = 0; i < 32; i++) begin
                dnpu_config_reg[i] <= 32'd0;
            end
        end else if (s_axi_awvalid && s_axi_wvalid) begin
            case (s_axi_awaddr[7:0])
                8'h00: dnpu_cmd_reg <= s_axi_wdata;
                8'h10: dnpu_config_reg[0] <= s_axi_wdata;   // M dimension
                8'h14: dnpu_config_reg[1] <= s_axi_wdata;   // N dimension
                8'h18: dnpu_config_reg[2] <= s_axi_wdata;   // K dimension
                8'h1C: dnpu_config_reg[3] <= s_axi_wdata;   // Data type
                8'h20: dnpu_config_reg[4] <= s_axi_wdata;   // Num heads
                8'h24: dnpu_config_reg[5] <= s_axi_wdata;   // Head dim
                8'h28: dnpu_config_reg[6] <= s_axi_wdata;   // Seq len Q
                8'h2C: dnpu_config_reg[7] <= s_axi_wdata;   // Seq len KV
                8'h30: dnpu_config_reg[8] <= s_axi_wdata;   // Sparse enable
                8'h40: dma_src_addr[31:0] <= s_axi_wdata;
                8'h44: dma_src_addr[47:32] <= s_axi_wdata[15:0];
                8'h48: dma_dst_addr[31:0] <= s_axi_wdata;
                8'h4C: dma_dst_addr[47:32] <= s_axi_wdata[15:0];
                8'h50: dma_length <= s_axi_wdata;
                default: ;
            endcase
        end
    end
    
    // Status register
    always_comb begin
        dnpu_status_reg = 32'd0;
        dnpu_status_reg[0] = |dle_busy;         // Any DLE busy
        dnpu_status_reg[1] = &dle_done;         // All DLE done
        dnpu_status_reg[2] = attention_busy;    // Attention unit busy
        dnpu_status_reg[3] = attention_done;    // Attention unit done
        dnpu_status_reg[4] = dma_busy;          // DMA busy
        dnpu_status_reg[8] = kv_cache_valid;    // KV-Cache active
    end
    
    //=========================================================================
    // Deep Learning Engine Instances
    //=========================================================================
    
    generate
        for (genvar dle = 0; dle < 8; dle++) begin : gen_dle_engines
            dle_core #(
                .DLE_ID(dle)
            ) dle_core_inst (
                .clk            (clk),
                .rst_n          (rst_n),
                
                // Control
                .start          (dle_start[dle]),
                .busy           (dle_busy[dle]),
                .done           (dle_done[dle]),
                
                // Configuration
                .m_dim          (dnpu_config_reg[0][15:0]),
                .n_dim          (dnpu_config_reg[1][15:0]),
                .k_dim          (dnpu_config_reg[2][15:0]),
                .data_type      (dnpu_config_reg[3][2:0]),
                .sparse_enable  (dnpu_config_reg[8][0]),
                
                // Memory interface (to shared SRAM)
                .mem_addr       (),
                .mem_wdata      (),
                .mem_wstrb      (),
                .mem_write      (),
                .mem_valid      (),
                .mem_rdata      (512'd0),
                .mem_ready      (1'b1)
            );
        end
    endgenerate
    
    //=========================================================================
    // Transformer Attention Unit
    //=========================================================================
    
    transformer_accel transformer_accel_inst (
        .clk                (clk),
        .rst_n              (rst_n),
        
        // Control
        .start              (attention_start),
        .busy               (attention_busy),
        .done               (attention_done),
        
        // Configuration
        .num_heads          (attention_num_heads),
        .head_dim           (attention_head_dim),
        .seq_len_q          (attention_seq_len_q),
        .seq_len_kv         (attention_seq_len_kv),
        .causal_mask        (dnpu_config_reg[8][1]),
        .use_rotary         (dnpu_config_reg[8][2]),
        
        // KV-Cache interface
        .kv_cache_addr      (kv_cache_addr),
        .kv_cache_wdata     (kv_cache_wdata),
        .kv_cache_wstrb     (kv_cache_wstrb),
        .kv_cache_write     (kv_cache_write),
        .kv_cache_valid     (kv_cache_valid),
        .kv_cache_rdata     (kv_cache_rdata),
        .kv_cache_ready     (kv_cache_ready),
        
        // DLE dispatch
        .dle_start          (dle_start),
        .dle_busy           (dle_busy),
        .dle_done           (dle_done)
    );
    
    //=========================================================================
    // Interrupt Generation
    //=========================================================================
    
    assign irq_done = &dle_done && attention_done && !dma_busy;
    assign irq_error = 1'b0;

    //=========================================================================
    // AXI Slave Interface
    //=========================================================================
    
    assign s_axi_awready = 1'b1;
    assign s_axi_wready = 1'b1;
    assign s_axi_bid = s_axi_awid;
    assign s_axi_bresp = 2'b00;
    assign s_axi_bvalid = s_axi_bready && s_axi_wvalid && s_axi_wlast;
    
    assign s_axi_arready = 1'b1;
    assign s_axi_rid = s_axi_arid;
    assign s_axi_rresp = 2'b00;
    assign s_axi_rlast = 1'b1;
    assign s_axi_rvalid = s_axi_arvalid;
    
    always_comb begin
        s_axi_rdata = 64'd0;
        case (s_axi_araddr[7:0])
            8'h00: s_axi_rdata = {32'd0, dnpu_cmd_reg};
            8'h04: s_axi_rdata = {32'd0, dnpu_status_reg};
            8'h10: s_axi_rdata = {32'd0, dnpu_config_reg[0]};
            8'h14: s_axi_rdata = {32'd0, dnpu_config_reg[1]};
            8'h18: s_axi_rdata = {32'd0, dnpu_config_reg[2]};
            8'h1C: s_axi_rdata = {32'd0, dnpu_config_reg[3]};
            8'h20: s_axi_rdata = {32'd0, dnpu_config_reg[4]};
            default: s_axi_rdata = 64'd0;
        endcase
    end

endmodule
