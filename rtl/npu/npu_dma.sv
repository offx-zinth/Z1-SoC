//=============================================================================
// Module: npu_dma
// Description: DMA Engine for NPU data movement
// Version: 1.0
//=============================================================================

`include "soc_defines.vh"

module npu_dma (
    input  logic        clk,
    input  logic        rst_n,
    
    // Control interface
    input  logic [47:0] src_addr,
    input  logic [47:0] dst_addr,
    input  logic [31:0] length,
    input  logic        start,
    output logic        done,
    output logic        busy,
    
    // AXI Master interface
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
    output logic        m_axi_rready
);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // FSM states
    typedef enum logic [2:0] {
        IDLE,
        READ_REQ,
        READ_DATA,
        WRITE_REQ,
        WRITE_DATA,
        WAIT_RESP,
        DONE_STATE
    } dma_state_t;
    
    dma_state_t state, next_state;
    
    // Transfer tracking
    logic [47:0]    current_src_addr;
    logic [47:0]    current_dst_addr;
    logic [31:0]    remaining_bytes;
    logic [7:0]     burst_len;
    logic           read_pending;
    
    // Data buffer for read-write
    logic [511:0]   data_buffer;
    logic           buffer_valid;
    
    //=========================================================================
    // State Machine
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end
    
    always_comb begin
        next_state = state;
        
        case (state)
            IDLE: begin
                if (start) next_state = READ_REQ;
            end
            
            READ_REQ: begin
                if (m_axi_arready) next_state = READ_DATA;
            end
            
            READ_DATA: begin
                if (m_axi_rvalid && m_axi_rlast) begin
                    if (remaining_bytes <= 64) next_state = WRITE_REQ;
                    else next_state = READ_REQ;
                end
            end
            
            WRITE_REQ: begin
                if (m_axi_awready) next_state = WRITE_DATA;
            end
            
            WRITE_DATA: begin
                if (m_axi_wready) next_state = WAIT_RESP;
            end
            
            WAIT_RESP: begin
                if (m_axi_bvalid) begin
                    if (remaining_bytes == 0) next_state = DONE_STATE;
                    else next_state = READ_REQ;
                end
            end
            
            DONE_STATE: begin
                next_state = IDLE;
            end
        endcase
    end
    
    //=========================================================================
    // Address and Counter Management
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_src_addr <= 48'd0;
            current_dst_addr <= 48'd0;
            remaining_bytes <= 32'd0;
        end else begin
            if (state == IDLE && start) begin
                current_src_addr <= src_addr;
                current_dst_addr <= dst_addr;
                remaining_bytes <= length;
            end else if (state == READ_DATA && m_axi_rvalid) begin
                current_src_addr <= current_src_addr + 64;
                remaining_bytes <= (remaining_bytes > 64) ? remaining_bytes - 64 : 32'd0;
            end else if (state == WRITE_DATA && m_axi_wready) begin
                current_dst_addr <= current_dst_addr + 64;
            end
        end
    end
    
    //=========================================================================
    // Data Buffer
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_buffer <= 512'd0;
            buffer_valid <= 1'b0;
        end else begin
            if (state == READ_DATA && m_axi_rvalid) begin
                data_buffer <= m_axi_rdata;
                buffer_valid <= 1'b1;
            end else if (state == WRITE_DATA) begin
                buffer_valid <= 1'b0;
            end
        end
    end
    
    //=========================================================================
    // AXI Read Interface
    //=========================================================================
    
    assign m_axi_arid = 8'd0;
    assign m_axi_araddr = current_src_addr;
    assign m_axi_arlen = (remaining_bytes >= 4096) ? 8'd63 : 
                         (remaining_bytes[9:6] > 0) ? remaining_bytes[9:6] - 1'b1 : 8'd0;
    assign m_axi_arsize = 3'b110;  // 64 bytes
    assign m_axi_arburst = 2'b01;  // INCR
    assign m_axi_arvalid = (state == READ_REQ);
    assign m_axi_rready = (state == READ_DATA);
    
    //=========================================================================
    // AXI Write Interface
    //=========================================================================
    
    assign m_axi_awid = 8'd0;
    assign m_axi_awaddr = current_dst_addr;
    assign m_axi_awlen = 8'd0;  // Single beat for now
    assign m_axi_awsize = 3'b110;  // 64 bytes
    assign m_axi_awburst = 2'b01;  // INCR
    assign m_axi_awvalid = (state == WRITE_REQ);
    
    assign m_axi_wdata = data_buffer;
    assign m_axi_wstrb = 64'hFFFFFFFFFFFFFFFF;
    assign m_axi_wlast = 1'b1;
    assign m_axi_wvalid = (state == WRITE_DATA) && buffer_valid;
    
    assign m_axi_bready = (state == WAIT_RESP);
    
    //=========================================================================
    // Status Outputs
    //=========================================================================
    
    assign busy = (state != IDLE);
    assign done = (state == DONE_STATE);

endmodule
