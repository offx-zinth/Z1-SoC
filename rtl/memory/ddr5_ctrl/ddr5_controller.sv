//=============================================================================
// Module: ddr5_controller
// Description: DDR5 Memory Controller - 8-channel, 128GB total
// Version: 1.0
// 
// Features:
// - DDR5-6400 (6400 MT/s)
// - 8 independent channels
// - 16GB per channel (128GB total)
// - Bank management and refresh scheduling
// - ECC support (on-die + side-band)
// - Read/write scheduling and optimization
//=============================================================================

`include "soc_defines.vh"

module ddr5_controller (
    input  logic        clk,            // Controller clock (1GHz)
    input  logic        clk_ddr,        // DDR PHY clock (3.2GHz for DDR5-6400)
    input  logic        rst_n,
    
    // AXI Slave interface (from NoC)
    input  logic [7:0]  s_axi_awid,
    input  logic [47:0] s_axi_awaddr,
    input  logic [7:0]  s_axi_awlen,
    input  logic [2:0]  s_axi_awsize,
    input  logic [1:0]  s_axi_awburst,
    input  logic [3:0]  s_axi_awqos,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,
    
    input  logic [511:0] s_axi_wdata,
    input  logic [63:0]  s_axi_wstrb,
    input  logic         s_axi_wlast,
    input  logic         s_axi_wvalid,
    output logic         s_axi_wready,
    
    output logic [7:0]  s_axi_bid,
    output logic [1:0]  s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,
    
    input  logic [7:0]  s_axi_arid,
    input  logic [47:0] s_axi_araddr,
    input  logic [7:0]  s_axi_arlen,
    input  logic [2:0]  s_axi_arsize,
    input  logic [1:0]  s_axi_arburst,
    input  logic [3:0]  s_axi_arqos,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,
    
    output logic [7:0]  s_axi_rid,
    output logic [511:0] s_axi_rdata,
    output logic [1:0]  s_axi_rresp,
    output logic        s_axi_rlast,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready,
    
    // DDR5 PHY interface (per channel)
    output logic [7:0]  ddr_ck_p,       // Differential clock per channel
    output logic [7:0]  ddr_ck_n,
    output logic [7:0]  ddr_cs_n,       // Chip select
    output logic [7:0]  ddr_act_n,      // Activate
    output logic [63:0] ddr_ca,         // Command/Address (shared)
    output logic [7:0]  ddr_par,        // Parity
    inout  logic [63:0] ddr_dq [7:0],   // Data per channel
    inout  logic [7:0]  ddr_dqs_p [7:0],// Data strobe
    inout  logic [7:0]  ddr_dqs_n [7:0],
    output logic [7:0]  ddr_dm_n,       // Data mask
    input  logic [7:0]  ddr_alert_n,    // Alert
    
    // Status
    output logic [31:0] mem_status,
    output logic        cal_complete
);

    //=========================================================================
    // Local Parameters
    //=========================================================================
    localparam int NUM_CHANNELS = 8;
    localparam int PAGE_SIZE = 8192;        // 8KB page
    localparam int BANK_GROUPS = 8;
    localparam int BANKS_PER_GROUP = 4;
    localparam int ROW_BITS = 18;
    localparam int COL_BITS = 10;
    
    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // Channel selection
    logic [2:0]      channel_sel;
    logic [47:0]     aligned_addr;
    
    // Per-channel request queues
    logic [7:0]      channel_req_valid;
    logic [7:0]      channel_req_write;
    logic [47:0]     channel_req_addr [7:0];
    logic [511:0]    channel_req_wdata [7:0];
    logic [7:0]      channel_req_ready;
    
    // Per-channel response queues
    logic [7:0]      channel_resp_valid;
    logic [511:0]    channel_resp_rdata [7:0];
    logic [7:0]      channel_resp_ready;
    
    // Scheduler signals
    logic [7:0]      sched_cmd_valid;
    logic [7:0]      sched_cmd_type;    // 0=RD, 1=WR, 2=ACT, 3=PRE, 4=REF
    logic [7:0]      sched_channel;
    logic [31:0]     sched_row;
    logic [4:0]      sched_bank_group;
    logic [1:0]      sched_bank;
    logic [9:0]      sched_column;
    
    // Refresh tracking
    logic [7:0]      refresh_pending;
    logic [15:0]     refresh_timer [7:0];
    
    // Bank status per channel
    typedef struct packed {
        logic           active;
        logic [31:0]    open_row;
        logic           hit;
    } bank_status_t;
    
    bank_status_t    bank_status [7:0][7:0][3:0];  // [channel][bank_group][bank]
    
    // Calibration state
    logic            phy_cal_done [7:0];
    
    //=========================================================================
    // Address Decoding
    //=========================================================================
    
    // DDR5 Address mapping (interleaved across channels)
    // Bits [5:3] select channel for cache line interleaving
    always_comb begin
        channel_sel = s_axi_awvalid ? s_axi_awaddr[5:3] : s_axi_araddr[5:3];
        aligned_addr = s_axi_awvalid ? s_axi_awaddr : s_axi_araddr;
    end
    
    //=========================================================================
    // Request Routing
    //=========================================================================
    
    // Route incoming requests to appropriate channel
    generate
        for (genvar ch = 0; ch < 8; ch++) begin : gen_channel_routing
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    channel_req_valid[ch] <= 1'b0;
                    channel_req_write[ch] <= 1'b0;
                    channel_req_addr[ch] <= 48'd0;
                    channel_req_wdata[ch] <= 512'd0;
                end else begin
                    // Write request
                    if (s_axi_awvalid && s_axi_awready && (channel_sel == ch)) begin
                        channel_req_valid[ch] <= 1'b1;
                        channel_req_write[ch] <= 1'b1;
                        channel_req_addr[ch] <= s_axi_awaddr;
                        channel_req_wdata[ch] <= s_axi_wdata;
                    end
                    // Read request
                    else if (s_axi_arvalid && s_axi_arready && (channel_sel == ch)) begin
                        channel_req_valid[ch] <= 1'b1;
                        channel_req_write[ch] <= 1'b0;
                        channel_req_addr[ch] <= s_axi_araddr;
                    end else begin
                        channel_req_valid[ch] <= 1'b0;
                    end
                end
            end
        end
    endgenerate
    
    //=========================================================================
    // Channel Controllers
    //=========================================================================
    
    generate
        for (genvar ch = 0; ch < 8; ch++) begin : gen_channel_controllers
            ddr5_channel #(
                .CHANNEL_ID(ch)
            ) ddr5_channel_inst (
                .clk            (clk),
                .clk_ddr        (clk_ddr),
                .rst_n          (rst_n),
                
                // Request interface
                .req_valid      (channel_req_valid[ch]),
                .req_write      (channel_req_write[ch]),
                .req_addr       (channel_req_addr[ch]),
                .req_wdata      (channel_req_wdata[ch]),
                .req_ready      (channel_req_ready[ch]),
                
                // Response interface
                .resp_valid     (channel_resp_valid[ch]),
                .resp_rdata     (channel_resp_rdata[ch]),
                .resp_ready     (channel_resp_ready[ch]),
                
                // DDR5 PHY signals (single channel)
                .ddr_ck_p       (ddr_ck_p[ch]),
                .ddr_ck_n       (ddr_ck_n[ch]),
                .ddr_cs_n       (ddr_cs_n[ch]),
                .ddr_act_n      (ddr_act_n[ch]),
                .ddr_ca         (ddr_ca[ch*8 +: 8]),
                .ddr_par        (ddr_par[ch]),
                .ddr_dq         (ddr_dq[ch]),
                .ddr_dqs_p      (ddr_dqs_p[ch]),
                .ddr_dqs_n      (ddr_dqs_n[ch]),
                .ddr_dm_n       (ddr_dm_n[ch]),
                .ddr_alert_n    (ddr_alert_n[ch]),
                
                // Status
                .cal_done       (phy_cal_done[ch])
            );
        end
    endgenerate
    
    //=========================================================================
    // AXI Response Generation
    //=========================================================================
    
    // Simplified response - actual would be more complex with reordering
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_axi_awready <= 1'b1;
            s_axi_wready <= 1'b1;
            s_axi_bvalid <= 1'b0;
            s_axi_arready <= 1'b1;
            s_axi_rvalid <= 1'b0;
        end else begin
            // Write response
            if (s_axi_wvalid && s_axi_wlast) begin
                s_axi_bvalid <= 1'b1;
            end else if (s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
            
            // Read response
            if (s_axi_arvalid) begin
                s_axi_rvalid <= 1'b1;
            end else if (s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end
    
    assign s_axi_bid = s_axi_awid;
    assign s_axi_bresp = 2'b00;  // OKAY
    assign s_axi_rid = s_axi_arid;
    assign s_axi_rresp = 2'b00;
    assign s_axi_rlast = 1'b1;
    
    // Read data (multiplex from channels)
    always_comb begin
        s_axi_rdata = channel_resp_rdata[channel_sel];
    end
    
    //=========================================================================
    // Status
    //=========================================================================
    
    assign cal_complete = &phy_cal_done;
    
    always_comb begin
        mem_status = 32'd0;
        mem_status[0] = cal_complete;
        mem_status[7:1] = refresh_pending;
    end

endmodule
