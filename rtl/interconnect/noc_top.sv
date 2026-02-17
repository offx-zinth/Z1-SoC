//=============================================================================
// Module: noc_top
// Description: Network-on-Chip Top Level - 4x4 Mesh Topology
// Version: 1.0
// 
// Features:
// - 4x4 mesh topology
// - 512-bit data width
// - 4 virtual channels
// - AXI5/ACE protocol support
// - QoS support
//=============================================================================

`include "soc_defines.vh"

module noc_top (
    input  logic        clk,
    input  logic        rst_n,
    
    // CPU cluster interface
    input  logic [7:0]  cpu_axi_awid [7:0],
    input  logic [47:0] cpu_axi_awaddr [7:0],
    input  logic [7:0]  cpu_axi_awlen [7:0],
    input  logic [2:0]  cpu_axi_awsize [7:0],
    input  logic [1:0]  cpu_axi_awburst [7:0],
    input  logic [3:0]  cpu_axi_awqos [7:0],
    input  logic        cpu_axi_awvalid [7:0],
    output logic        cpu_axi_awready [7:0],
    
    input  logic [63:0] cpu_axi_wdata [7:0],
    input  logic [7:0]  cpu_axi_wstrb [7:0],
    input  logic        cpu_axi_wlast [7:0],
    input  logic        cpu_axi_wvalid [7:0],
    output logic        cpu_axi_wready [7:0],
    
    output logic [7:0]  cpu_axi_bid [7:0],
    output logic [1:0]  cpu_axi_bresp [7:0],
    output logic        cpu_axi_bvalid [7:0],
    input  logic        cpu_axi_bready [7:0],
    
    input  logic [7:0]  cpu_axi_arid [7:0],
    input  logic [47:0] cpu_axi_araddr [7:0],
    input  logic [7:0]  cpu_axi_arlen [7:0],
    input  logic [2:0]  cpu_axi_arsize [7:0],
    input  logic [1:0]  cpu_axi_arburst [7:0],
    input  logic [3:0]  cpu_axi_arqos [7:0],
    input  logic        cpu_axi_arvalid [7:0],
    output logic        cpu_axi_arready [7:0],
    
    output logic [7:0]  cpu_axi_rid [7:0],
    output logic [63:0] cpu_axi_rdata [7:0],
    output logic [1:0]  cpu_axi_rresp [7:0],
    output logic        cpu_axi_rlast [7:0],
    output logic        cpu_axi_rvalid [7:0],
    input  logic        cpu_axi_rready [7:0],
    
    // NPU interface
    input  logic [7:0]  npu_axi_awid,
    input  logic [47:0] npu_axi_awaddr,
    input  logic [7:0]  npu_axi_awlen,
    input  logic [2:0]  npu_axi_awsize,
    input  logic [1:0]  npu_axi_awburst,
    input  logic        npu_axi_awvalid,
    output logic        npu_axi_awready,
    
    input  logic [511:0] npu_axi_wdata,
    input  logic [63:0]  npu_axi_wstrb,
    input  logic         npu_axi_wlast,
    input  logic         npu_axi_wvalid,
    output logic         npu_axi_wready,
    
    output logic [7:0]  npu_axi_bid,
    output logic [1:0]  npu_axi_bresp,
    output logic        npu_axi_bvalid,
    input  logic        npu_axi_bready,
    
    input  logic [7:0]  npu_axi_arid,
    input  logic [47:0] npu_axi_araddr,
    input  logic [7:0]  npu_axi_arlen,
    input  logic [2:0]  npu_axi_arsize,
    input  logic [1:0]  npu_axi_arburst,
    input  logic        npu_axi_arvalid,
    output logic        npu_axi_arready,
    
    output logic [7:0]  npu_axi_rid,
    output logic [511:0] npu_axi_rdata,
    output logic [1:0]  npu_axi_rresp,
    output logic        npu_axi_rlast,
    output logic        npu_axi_rvalid,
    input  logic        npu_axi_rready,
    
    // DNPU interface
    input  logic [7:0]  dnpu_axi_awid,
    input  logic [47:0] dnpu_axi_awaddr,
    input  logic [7:0]  dnpu_axi_awlen,
    input  logic [2:0]  dnpu_axi_awsize,
    input  logic [1:0]  dnpu_axi_awburst,
    input  logic        dnpu_axi_awvalid,
    output logic        dnpu_axi_awready,
    
    input  logic [511:0] dnpu_axi_wdata,
    input  logic [63:0]  dnpu_axi_wstrb,
    input  logic         dnpu_axi_wlast,
    input  logic         dnpu_axi_wvalid,
    output logic         dnpu_axi_wready,
    
    output logic [7:0]  dnpu_axi_bid,
    output logic [1:0]  dnpu_axi_bresp,
    output logic        dnpu_axi_bvalid,
    input  logic        dnpu_axi_bready,
    
    input  logic [7:0]  dnpu_axi_arid,
    input  logic [47:0] dnpu_axi_araddr,
    input  logic [7:0]  dnpu_axi_arlen,
    input  logic [2:0]  dnpu_axi_arsize,
    input  logic [1:0]  dnpu_axi_arburst,
    input  logic        dnpu_axi_arvalid,
    output logic        dnpu_axi_arready,
    
    output logic [7:0]  dnpu_axi_rid,
    output logic [511:0] dnpu_axi_rdata,
    output logic [1:0]  dnpu_axi_rresp,
    output logic        dnpu_axi_rlast,
    output logic        dnpu_axi_rvalid,
    input  logic        dnpu_axi_rready,
    
    // Memory controller interface
    output logic [7:0]  mem_axi_awid,
    output logic [47:0] mem_axi_awaddr,
    output logic [7:0]  mem_axi_awlen,
    output logic [2:0]  mem_axi_awsize,
    output logic [1:0]  mem_axi_awburst,
    output logic [3:0]  mem_axi_awqos,
    output logic        mem_axi_awvalid,
    input  logic        mem_axi_awready,
    
    output logic [511:0] mem_axi_wdata,
    output logic [63:0]  mem_axi_wstrb,
    output logic         mem_axi_wlast,
    output logic         mem_axi_wvalid,
    input  logic         mem_axi_wready,
    
    input  logic [7:0]  mem_axi_bid,
    input  logic [1:0]  mem_axi_bresp,
    input  logic        mem_axi_bvalid,
    output logic        mem_axi_bready,
    
    output logic [7:0]  mem_axi_arid,
    output logic [47:0] mem_axi_araddr,
    output logic [7:0]  mem_axi_arlen,
    output logic [2:0]  mem_axi_arsize,
    output logic [1:0]  mem_axi_arburst,
    output logic [3:0]  mem_axi_arqos,
    output logic        mem_axi_arvalid,
    input  logic        mem_axi_arready,
    
    input  logic [7:0]  mem_axi_rid,
    input  logic [511:0] mem_axi_rdata,
    input  logic [1:0]  mem_axi_rresp,
    input  logic        mem_axi_rlast,
    input  logic        mem_axi_rvalid,
    output logic        mem_axi_rready
);

    //=========================================================================
    // Local Parameters
    //=========================================================================
    localparam int MESH_ROWS = 4;
    localparam int MESH_COLS = 4;
    localparam int NUM_ROUTERS = MESH_ROWS * MESH_COLS;
    localparam int DATA_WIDTH = 512;
    localparam int NUM_VC = 4;
    
    //=========================================================================
    // NoC Flit Definition
    //=========================================================================
    typedef struct packed {
        logic [1:0]     flit_type;      // 00=HEAD, 01=BODY, 10=TAIL, 11=HEAD_TAIL
        logic [1:0]     vc;             // Virtual channel
        logic [3:0]     src_x;
        logic [3:0]     src_y;
        logic [3:0]     dest_x;
        logic [3:0]     dest_y;
        logic [47:0]    addr;
        logic [7:0]     id;
        logic [3:0]     qos;
        logic           write;
        logic [511:0]   data;
        logic [63:0]    strb;
        logic [7:0]     len;
    } noc_flit_t;
    
    //=========================================================================
    // Router Network
    //=========================================================================
    
    // Router interconnect signals
    noc_flit_t router_in_n  [NUM_ROUTERS-1:0];
    noc_flit_t router_in_s  [NUM_ROUTERS-1:0];
    noc_flit_t router_in_e  [NUM_ROUTERS-1:0];
    noc_flit_t router_in_w  [NUM_ROUTERS-1:0];
    noc_flit_t router_out_n [NUM_ROUTERS-1:0];
    noc_flit_t router_out_s [NUM_ROUTERS-1:0];
    noc_flit_t router_out_e [NUM_ROUTERS-1:0];
    noc_flit_t router_out_w [NUM_ROUTERS-1:0];
    
    logic [NUM_ROUTERS-1:0] router_in_n_valid;
    logic [NUM_ROUTERS-1:0] router_in_s_valid;
    logic [NUM_ROUTERS-1:0] router_in_e_valid;
    logic [NUM_ROUTERS-1:0] router_in_w_valid;
    logic [NUM_ROUTERS-1:0] router_out_n_valid;
    logic [NUM_ROUTERS-1:0] router_out_s_valid;
    logic [NUM_ROUTERS-1:0] router_out_e_valid;
    logic [NUM_ROUTERS-1:0] router_out_w_valid;
    
    logic [NUM_ROUTERS-1:0] router_in_n_ready;
    logic [NUM_ROUTERS-1:0] router_in_s_ready;
    logic [NUM_ROUTERS-1:0] router_in_e_ready;
    logic [NUM_ROUTERS-1:0] router_in_w_ready;
    logic [NUM_ROUTERS-1:0] router_out_n_ready;
    logic [NUM_ROUTERS-1:0] router_out_s_ready;
    logic [NUM_ROUTERS-1:0] router_out_e_ready;
    logic [NUM_ROUTERS-1:0] router_out_w_ready;
    
    // Local port signals per router
    noc_flit_t router_local_in  [NUM_ROUTERS-1:0];
    noc_flit_t router_local_out [NUM_ROUTERS-1:0];
    logic [NUM_ROUTERS-1:0] router_local_in_valid;
    logic [NUM_ROUTERS-1:0] router_local_out_valid;
    logic [NUM_ROUTERS-1:0] router_local_in_ready;
    logic [NUM_ROUTERS-1:0] router_local_out_ready;
    
    //=========================================================================
    // Generate Router Array
    //=========================================================================
    
    generate
        for (genvar row = 0; row < MESH_ROWS; row++) begin : gen_row
            for (genvar col = 0; col < MESH_COLS; col++) begin : gen_col
                localparam int router_id = row * MESH_COLS + col;
                
                noc_router #(
                    .ROUTER_ID(router_id),
                    .POS_X(col),
                    .POS_Y(row)
                ) noc_router_inst (
                    .clk            (clk),
                    .rst_n          (rst_n),
                    
                    // North port
                    .in_n_flit      (row > 0 ? router_out_s[router_id - MESH_COLS] : '0),
                    .in_n_valid     (row > 0 ? router_out_s_valid[router_id - MESH_COLS] : 1'b0),
                    .in_n_ready     (router_in_n_ready[router_id]),
                    .out_n_flit     (router_out_n[router_id]),
                    .out_n_valid    (router_out_n_valid[router_id]),
                    .out_n_ready    (row > 0 ? router_in_s_ready[router_id - MESH_COLS] : 1'b0),
                    
                    // South port
                    .in_s_flit      (row < MESH_ROWS-1 ? router_out_n[router_id + MESH_COLS] : '0),
                    .in_s_valid     (row < MESH_ROWS-1 ? router_out_n_valid[router_id + MESH_COLS] : 1'b0),
                    .in_s_ready     (router_in_s_ready[router_id]),
                    .out_s_flit     (router_out_s[router_id]),
                    .out_s_valid    (router_out_s_valid[router_id]),
                    .out_s_ready    (row < MESH_ROWS-1 ? router_in_n_ready[router_id + MESH_COLS] : 1'b0),
                    
                    // East port
                    .in_e_flit      (col < MESH_COLS-1 ? router_out_w[router_id + 1] : '0),
                    .in_e_valid     (col < MESH_COLS-1 ? router_out_w_valid[router_id + 1] : 1'b0),
                    .in_e_ready     (router_in_e_ready[router_id]),
                    .out_e_flit     (router_out_e[router_id]),
                    .out_e_valid    (router_out_e_valid[router_id]),
                    .out_e_ready    (col < MESH_COLS-1 ? router_in_w_ready[router_id + 1] : 1'b0),
                    
                    // West port
                    .in_w_flit      (col > 0 ? router_out_e[router_id - 1] : '0),
                    .in_w_valid     (col > 0 ? router_out_e_valid[router_id - 1] : 1'b0),
                    .in_w_ready     (router_in_w_ready[router_id]),
                    .out_w_flit     (router_out_w[router_id]),
                    .out_w_valid    (router_out_w_valid[router_id]),
                    .out_w_ready    (col > 0 ? router_in_e_ready[router_id - 1] : 1'b0),
                    
                    // Local port
                    .local_in_flit  (router_local_in[router_id]),
                    .local_in_valid (router_local_in_valid[router_id]),
                    .local_in_ready (router_local_in_ready[router_id]),
                    .local_out_flit (router_local_out[router_id]),
                    .local_out_valid(router_local_out_valid[router_id]),
                    .local_out_ready(router_local_out_ready[router_id])
                );
            end
        end
    endgenerate
    
    //=========================================================================
    // Endpoint Connection (Simplified)
    //=========================================================================
    
    // Connect CPU cores to routers (routers 0-3)
    // Connect NPU to routers (routers 4-5)
    // Connect DNPU to routers (routers 6-9)
    // Connect memory controllers to routers (routers 12-15)
    
    // Simplified endpoint connections
    // In actual implementation, would have AXI-to-NoC bridges
    
    always_comb begin
        // Default all ready
        for (int i = 0; i < NUM_ROUTERS; i++) begin
            router_local_in_ready[i] = 1'b1;
            router_local_out_ready[i] = 1'b1;
        end
    end
    
    //=========================================================================
    // Memory Interface (from NoC to DDR controller)
    //=========================================================================
    
    // Simplified - connect memory router to DDR controller
    always_comb begin
        mem_axi_awid     = router_local_in[12].id;
        mem_axi_awaddr   = router_local_in[12].addr;
        mem_axi_awlen    = router_local_in[12].len;
        mem_axi_awsize   = 3'b110;  // 64 bytes
        mem_axi_awburst  = 2'b01;   // INCR
        mem_axi_awqos    = router_local_in[12].qos;
        mem_axi_awvalid  = router_local_in_valid[12] && router_local_in[12].write;
        mem_axi_wdata    = router_local_in[12].data;
        mem_axi_wstrb    = router_local_in[12].strb;
        mem_axi_wlast    = (router_local_in[12].flit_type == 2'b10 || 
                           router_local_in[12].flit_type == 2'b11);
        mem_axi_wvalid   = router_local_in_valid[12] && router_local_in[12].write;
        mem_axi_bready   = 1'b1;
        
        mem_axi_arid     = router_local_in[12].id;
        mem_axi_araddr   = router_local_in[12].addr;
        mem_axi_arlen    = router_local_in[12].len;
        mem_axi_arsize   = 3'b110;
        mem_axi_arburst  = 2'b01;
        mem_axi_arqos    = router_local_in[12].qos;
        mem_axi_arvalid  = router_local_in_valid[12] && !router_local_in[12].write;
        mem_axi_rready   = 1'b1;
    end
    
    // Response from memory
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            router_local_out[12].flit_type <= 2'b00;
            router_local_out[12].valid <= 1'b0;
        end else begin
            // Write response
            if (mem_axi_bvalid) begin
                router_local_out[12].flit_type <= 2'b11;  // HEAD_TAIL
                router_local_out[12].id <= mem_axi_bid;
                router_local_out[12].write <= 1'b1;
                router_local_out_valid[12] <= 1'b1;
            end
            // Read response
            else if (mem_axi_rvalid) begin
                router_local_out[12].flit_type <= mem_axi_rlast ? 2'b11 : 2'b01;
                router_local_out[12].id <= mem_axi_rid;
                router_local_out[12].data <= mem_axi_rdata;
                router_local_out[12].write <= 1'b0;
                router_local_out_valid[12] <= 1'b1;
            end else begin
                router_local_out_valid[12] <= 1'b0;
            end
        end
    end

endmodule
