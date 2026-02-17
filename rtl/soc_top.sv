//=============================================================================
// Module: soc_top
// Description: Z1-SoC Top Level Integration
// Version: 1.0
// 
// Complete System-on-Chip integrating:
// - 8-core RISC-V CPU complex
// - NPU (96 TOPS INT8)
// - DNPU (192 TOPS INT8)
// - DDR5 Memory Controller (128GB)
// - Network-on-Chip
// - Peripheral subsystem
//=============================================================================

`include "soc_defines.vh"

module soc_top (
    // Clock and Reset
    input  logic        clk_ref,        // Reference clock (100MHz)
    input  logic        clk_ddr,        // DDR PHY clock (3.2GHz)
    input  logic        rst_n,
    
    // DDR5 Memory Interface
    output logic [7:0]  ddr_ck_p,
    output logic [7:0]  ddr_ck_n,
    output logic [7:0]  ddr_cs_n,
    output logic [7:0]  ddr_act_n,
    output logic [63:0] ddr_ca,
    output logic [7:0]  ddr_par,
    inout  logic [63:0] ddr_dq [7:0],
    inout  logic [7:0]  ddr_dqs_p [7:0],
    inout  logic [7:0]  ddr_dqs_n [7:0],
    output logic [7:0]  ddr_dm_n,
    input  logic [7:0]  ddr_alert_n,
    
    // PCIe Gen5 x16
    output logic [15:0] pcie_txp,
    output logic [15:0] pcie_txn,
    input  logic [15:0] pcie_rxp,
    input  logic [15:0] pcie_rxn,
    output logic        pcie_ref_clk_p,
    output logic        pcie_ref_clk_n,
    output logic        pcie_rst_n,
    
    // USB4
    output logic [3:0]  usb4_txp,
    output logic [3:0]  usb4_txn,
    input  logic [3:0]  usb4_rxp,
    input  logic [3:0]  usb4_rxn,
    
    // Display (HDMI 2.1 + DP 2.0)
    output logic        hdmi_txp [1:0],
    output logic        hdmi_txn [1:0],
    output logic        dp_txp [1:0],
    output logic        dp_txn [1:0],
    
    // GPIO
    inout  logic [63:0] gpio,
    
    // I2C
    inout  logic        i2c_sda,
    inout  logic        i2c_scl,
    
    // SPI
    output logic        spi_mosi,
    input  logic        spi_miso,
    output logic        spi_clk,
    output logic [7:0]  spi_cs_n,
    
    // UART
    output logic        uart_tx,
    input  logic        uart_rx,
    
    // Ethernet 10GbE
    output logic        eth_txp,
    output logic        eth_txn,
    input  logic        eth_rxp,
    input  logic        eth_rxn,
    output logic        eth_ref_clk,
    
    // JTAG for debug
    input  logic        jtag_tck,
    input  logic        jtag_tms,
    input  logic        jtag_tdi,
    output logic        jtag_tdo,
    input  logic        jtag_trst_n,
    
    // Misc
    input  logic        button,
    output logic [3:0]  led
);

    //=========================================================================
    // Clock Generation
    //=========================================================================
    
    // PLL outputs
    logic        clk_cpu;        // 3.0 GHz
    logic        clk_npu;        // 1.0 GHz
    logic        clk_dnpu;       // 1.0 GHz
    logic        clk_noc;        // 1.0 GHz
    logic        clk_periph;     // 500 MHz
    
    // Simplified clock generation (would use PLL in real implementation)
    assign clk_cpu = clk_ref;    // Placeholder
    assign clk_npu = clk_ref;
    assign clk_dnpu = clk_ref;
    assign clk_noc = clk_ref;
    assign clk_periph = clk_ref;
    
    //=========================================================================
    // Reset Synchronization
    //=========================================================================
    
    logic        rst_sync_n;
    logic        rst_cpu_n;
    logic        rst_npu_n;
    logic        rst_dnpu_n;
    logic        rst_mem_n;
    logic        rst_periph_n;
    
    // Reset synchronizer
    always_ff @(posedge clk_noc or negedge rst_n) begin
        if (!rst_n) rst_sync_n <= 1'b0;
        else rst_sync_n <= 1'b1;
    end
    
    assign rst_cpu_n = rst_sync_n;
    assign rst_npu_n = rst_sync_n;
    assign rst_dnpu_n = rst_sync_n;
    assign rst_mem_n = rst_sync_n;
    assign rst_periph_n = rst_sync_n;
    
    //=========================================================================
    // CPU Complex
    //=========================================================================
    
    // CPU to NoC interfaces
    logic [7:0]      cpu_awid [7:0];
    logic [47:0]     cpu_awaddr [7:0];
    logic [7:0]      cpu_awlen [7:0];
    logic [2:0]      cpu_awsize [7:0];
    logic [1:0]      cpu_awburst [7:0];
    logic [3:0]      cpu_awqos [7:0];
    logic            cpu_awvalid [7:0];
    logic            cpu_awready [7:0];
    logic [63:0]     cpu_wdata [7:0];
    logic [7:0]      cpu_wstrb [7:0];
    logic            cpu_wlast [7:0];
    logic            cpu_wvalid [7:0];
    logic            cpu_wready [7:0];
    logic [7:0]      cpu_bid [7:0];
    logic [1:0]      cpu_bresp [7:0];
    logic            cpu_bvalid [7:0];
    logic            cpu_bready [7:0];
    logic [7:0]      cpu_arid [7:0];
    logic [47:0]     cpu_araddr [7:0];
    logic [7:0]      cpu_arlen [7:0];
    logic [2:0]      cpu_arsize [7:0];
    logic [1:0]      cpu_arburst [7:0];
    logic [3:0]      cpu_arqos [7:0];
    logic            cpu_arvalid [7:0];
    logic            cpu_arready [7:0];
    logic [7:0]      cpu_rid [7:0];
    logic [63:0]     cpu_rdata [7:0];
    logic [1:0]      cpu_rresp [7:0];
    logic            cpu_rlast [7:0];
    logic            cpu_rvalid [7:0];
    logic            cpu_rready [7:0];
    
    // CPU interrupts
    logic            cpu_irq_ext [7:0];
    logic            cpu_irq_timer [7:0];
    logic            cpu_irq_soft [7:0];
    
    // CPU complex instance
    cpu_complex cpu_complex_inst (
        .clk            (clk_cpu),
        .rst_n          (rst_cpu_n),
        
        // NoC interfaces
        .m_axi_awid     (cpu_awid),
        .m_axi_awaddr   (cpu_awaddr),
        .m_axi_awlen    (cpu_awlen),
        .m_axi_awsize   (cpu_awsize),
        .m_axi_awburst  (cpu_awburst),
        .m_axi_awqos    (cpu_awqos),
        .m_axi_awvalid  (cpu_awvalid),
        .m_axi_awready  (cpu_awready),
        .m_axi_wdata    (cpu_wdata),
        .m_axi_wstrb    (cpu_wstrb),
        .m_axi_wlast    (cpu_wlast),
        .m_axi_wvalid   (cpu_wvalid),
        .m_axi_wready   (cpu_wready),
        .m_axi_bid      (cpu_bid),
        .m_axi_bresp    (cpu_bresp),
        .m_axi_bvalid   (cpu_bvalid),
        .m_axi_bready   (cpu_bready),
        .m_axi_arid     (cpu_arid),
        .m_axi_araddr   (cpu_araddr),
        .m_axi_arlen    (cpu_arlen),
        .m_axi_arsize   (cpu_arsize),
        .m_axi_arburst  (cpu_arburst),
        .m_axi_arqos    (cpu_arqos),
        .m_axi_arvalid  (cpu_arvalid),
        .m_axi_arready  (cpu_arready),
        .m_axi_rid      (cpu_rid),
        .m_axi_rdata    (cpu_rdata),
        .m_axi_rresp    (cpu_rresp),
        .m_axi_rlast    (cpu_rlast),
        .m_axi_rvalid   (cpu_rvalid),
        .m_axi_rready   (cpu_rready),
        
        // Interrupts
        .irq_ext        (cpu_irq_ext),
        .irq_timer      (cpu_irq_timer),
        .irq_soft       (cpu_irq_soft),
        
        // Debug
        .debug_halt_req ('0),
        .debug_resume_req ('0),
        .debug_halted   ()
    );
    
    //=========================================================================
    // NPU
    //=========================================================================
    
    // NPU to NoC interface
    logic [7:0]      npu_awid;
    logic [47:0]     npu_awaddr;
    logic [7:0]      npu_awlen;
    logic [2:0]      npu_awsize;
    logic [1:0]      npu_awburst;
    logic            npu_awvalid;
    logic            npu_awready;
    logic [511:0]    npu_wdata;
    logic [63:0]     npu_wstrb;
    logic            npu_wlast;
    logic            npu_wvalid;
    logic            npu_wready;
    logic [7:0]      npu_bid;
    logic [1:0]      npu_bresp;
    logic            npu_bvalid;
    logic            npu_bready;
    logic [7:0]      npu_arid;
    logic [47:0]     npu_araddr;
    logic [7:0]      npu_arlen;
    logic [2:0]      npu_arsize;
    logic [1:0]      npu_arburst;
    logic            npu_arvalid;
    logic            npu_arready;
    logic [7:0]      npu_rid;
    logic [511:0]    npu_rdata;
    logic [1:0]      npu_rresp;
    logic            npu_rlast;
    logic            npu_rvalid;
    logic            npu_rready;
    logic            npu_irq_done;
    logic            npu_irq_error;
    
    npu_top npu_top_inst (
        .clk            (clk_npu),
        .rst_n          (rst_npu_n),
        
        // Control interface (from CPU)
        .s_axi_awid     ('0),
        .s_axi_awaddr   (48'h0200_0000_0000),  // NPU register base
        .s_axi_awlen    ('0),
        .s_axi_awsize   (3'b011),
        .s_axi_awburst  (2'b01),
        .s_axi_awvalid  ('0),
        .s_axi_awready  (),
        .s_axi_wdata    ('0),
        .s_axi_wstrb    ('0),
        .s_axi_wlast    ('0),
        .s_axi_wvalid   ('0),
        .s_axi_wready   (),
        .s_axi_bid      (),
        .s_axi_bresp    (),
        .s_axi_bvalid   (),
        .s_axi_bready   ('0),
        .s_axi_arid     ('0),
        .s_axi_araddr   ('0),
        .s_axi_arlen    ('0),
        .s_axi_arsize   ('0),
        .s_axi_arburst  ('0),
        .s_axi_arvalid  ('0),
        .s_axi_arready  (),
        .s_axi_rid      (),
        .s_axi_rdata    (),
        .s_axi_rresp    (),
        .s_axi_rlast    (),
        .s_axi_rvalid   (),
        .s_axi_rready   ('0),
        
        // Memory interface (to NoC)
        .m_axi_awid     (npu_awid),
        .m_axi_awaddr   (npu_awaddr),
        .m_axi_awlen    (npu_awlen),
        .m_axi_awsize   (npu_awsize),
        .m_axi_awburst  (npu_awburst),
        .m_axi_awvalid  (npu_awvalid),
        .m_axi_awready  (npu_awready),
        .m_axi_wdata    (npu_wdata),
        .m_axi_wstrb    (npu_wstrb),
        .m_axi_wlast    (npu_wlast),
        .m_axi_wvalid   (npu_wvalid),
        .m_axi_wready   (npu_wready),
        .m_axi_bid      (npu_bid),
        .m_axi_bresp    (npu_bresp),
        .m_axi_bvalid   (npu_bvalid),
        .m_axi_bready   (npu_bready),
        .m_axi_arid     (npu_arid),
        .m_axi_araddr   (npu_araddr),
        .m_axi_arlen    (npu_arlen),
        .m_axi_arsize   (npu_arsize),
        .m_axi_arburst  (npu_arburst),
        .m_axi_arvalid  (npu_arvalid),
        .m_axi_arready  (npu_arready),
        .m_axi_rid      (npu_rid),
        .m_axi_rdata    (npu_rdata),
        .m_axi_rresp    (npu_rresp),
        .m_axi_rlast    (npu_rlast),
        .m_axi_rvalid   (npu_rvalid),
        .m_axi_rready   (npu_rready),
        
        .irq_done       (npu_irq_done),
        .irq_error      (npu_irq_error)
    );
    
    //=========================================================================
    // DNPU
    //=========================================================================
    
    // DNPU to NoC interface signals
    logic [7:0]      dnpu_awid;
    logic [47:0]     dnpu_awaddr;
    logic [7:0]      dnpu_awlen;
    logic [2:0]      dnpu_awsize;
    logic [1:0]      dnpu_awburst;
    logic            dnpu_awvalid;
    logic            dnpu_awready;
    logic [511:0]    dnpu_wdata;
    logic [63:0]     dnpu_wstrb;
    logic            dnpu_wlast;
    logic            dnpu_wvalid;
    logic            dnpu_wready;
    logic [7:0]      dnpu_bid;
    logic [1:0]      dnpu_bresp;
    logic            dnpu_bvalid;
    logic            dnpu_bready;
    logic [7:0]      dnpu_arid;
    logic [47:0]     dnpu_araddr;
    logic [7:0]      dnpu_arlen;
    logic [2:0]      dnpu_arsize;
    logic [1:0]      dnpu_arburst;
    logic            dnpu_arvalid;
    logic            dnpu_arready;
    logic [7:0]      dnpu_rid;
    logic [511:0]    dnpu_rdata;
    logic [1:0]      dnpu_rresp;
    logic            dnpu_rlast;
    logic            dnpu_rvalid;
    logic            dnpu_rready;
    logic            dnpu_irq_done;
    logic            dnpu_irq_error;
    
    dnpu_top dnpu_top_inst (
        .clk            (clk_dnpu),
        .rst_n          (rst_dnpu_n),
        
        // Control interface (from CPU)
        .s_axi_awid     ('0),
        .s_axi_awaddr   (48'h0300_0000_0000),  // DNPU register base
        .s_axi_awlen    ('0),
        .s_axi_awsize   (3'b011),
        .s_axi_awburst  (2'b01),
        .s_axi_awvalid  ('0),
        .s_axi_awready  (),
        .s_axi_wdata    ('0),
        .s_axi_wstrb    ('0),
        .s_axi_wlast    ('0),
        .s_axi_wvalid   ('0),
        .s_axi_wready   (),
        .s_axi_bid      (),
        .s_axi_bresp    (),
        .s_axi_bvalid   (),
        .s_axi_bready   ('0),
        .s_axi_arid     ('0),
        .s_axi_araddr   ('0),
        .s_axi_arlen    ('0),
        .s_axi_arsize   ('0),
        .s_axi_arburst  ('0),
        .s_axi_arvalid  ('0),
        .s_axi_arready  (),
        .s_axi_rid      (),
        .s_axi_rdata    (),
        .s_axi_rresp    (),
        .s_axi_rlast    (),
        .s_axi_rvalid   (),
        .s_axi_rready   ('0),
        
        // Memory interface (to NoC)
        .m_axi_awid     (dnpu_awid),
        .m_axi_awaddr   (dnpu_awaddr),
        .m_axi_awlen    (dnpu_awlen),
        .m_axi_awsize   (dnpu_awsize),
        .m_axi_awburst  (dnpu_awburst),
        .m_axi_awvalid  (dnpu_awvalid),
        .m_axi_awready  (dnpu_awready),
        .m_axi_wdata    (dnpu_wdata),
        .m_axi_wstrb    (dnpu_wstrb),
        .m_axi_wlast    (dnpu_wlast),
        .m_axi_wvalid   (dnpu_wvalid),
        .m_axi_wready   (dnpu_wready),
        .m_axi_bid      (dnpu_bid),
        .m_axi_bresp    (dnpu_bresp),
        .m_axi_bvalid   (dnpu_bvalid),
        .m_axi_bready   (dnpu_bready),
        .m_axi_arid     (dnpu_arid),
        .m_axi_araddr   (dnpu_araddr),
        .m_axi_arlen    (dnpu_arlen),
        .m_axi_arsize   (dnpu_arsize),
        .m_axi_arburst  (dnpu_arburst),
        .m_axi_arvalid  (dnpu_arvalid),
        .m_axi_arready  (dnpu_arready),
        .m_axi_rid      (dnpu_rid),
        .m_axi_rdata    (dnpu_rdata),
        .m_axi_rresp    (dnpu_rresp),
        .m_axi_rlast    (dnpu_rlast),
        .m_axi_rvalid   (dnpu_rvalid),
        .m_axi_rready   (dnpu_rready),
        
        .irq_done       (dnpu_irq_done),
        .irq_error      (dnpu_irq_error)
    );
    
    //=========================================================================
    // Network-on-Chip
    //=========================================================================
    
    noc_top noc_top_inst (
        .clk            (clk_noc),
        .rst_n          (rst_sync_n),
        
        // CPU interfaces
        .cpu_axi_awid   (cpu_awid),
        .cpu_axi_awaddr (cpu_awaddr),
        .cpu_axi_awlen  (cpu_awlen),
        .cpu_axi_awsize (cpu_awsize),
        .cpu_axi_awburst(cpu_awburst),
        .cpu_axi_awqos  (cpu_awqos),
        .cpu_axi_awvalid(cpu_awvalid),
        .cpu_axi_awready(cpu_awready),
        .cpu_axi_wdata  (cpu_wdata),
        .cpu_axi_wstrb  (cpu_wstrb),
        .cpu_axi_wlast  (cpu_wlast),
        .cpu_axi_wvalid (cpu_wvalid),
        .cpu_axi_wready (cpu_wready),
        .cpu_axi_bid    (cpu_bid),
        .cpu_axi_bresp  (cpu_bresp),
        .cpu_axi_bvalid (cpu_bvalid),
        .cpu_axi_bready (cpu_bready),
        .cpu_axi_arid   (cpu_arid),
        .cpu_axi_araddr (cpu_araddr),
        .cpu_axi_arlen  (cpu_arlen),
        .cpu_axi_arsize (cpu_arsize),
        .cpu_axi_arburst(cpu_arburst),
        .cpu_axi_arqos  (cpu_arqos),
        .cpu_axi_arvalid(cpu_arvalid),
        .cpu_axi_arready(cpu_arready),
        .cpu_axi_rid    (cpu_rid),
        .cpu_axi_rdata  (cpu_rdata),
        .cpu_axi_rresp  (cpu_rresp),
        .cpu_axi_rlast  (cpu_rlast),
        .cpu_axi_rvalid (cpu_rvalid),
        .cpu_axi_rready (cpu_rready),
        
        // NPU interface
        .npu_axi_awid   (npu_awid),
        .npu_axi_awaddr (npu_awaddr),
        .npu_axi_awlen  (npu_awlen),
        .npu_axi_awsize (npu_awsize),
        .npu_axi_awburst(npu_awburst),
        .npu_axi_awvalid(npu_awvalid),
        .npu_axi_awready(npu_awready),
        .npu_axi_wdata  (npu_wdata),
        .npu_axi_wstrb  (npu_wstrb),
        .npu_axi_wlast  (npu_wlast),
        .npu_axi_wvalid (npu_wvalid),
        .npu_axi_wready (npu_wready),
        .npu_axi_bid    (npu_bid),
        .npu_axi_bresp  (npu_bresp),
        .npu_axi_bvalid (npu_bvalid),
        .npu_axi_bready (npu_bready),
        .npu_axi_arid   (npu_arid),
        .npu_axi_araddr (npu_araddr),
        .npu_axi_arlen  (npu_arlen),
        .npu_axi_arsize (npu_arsize),
        .npu_axi_arburst(npu_arburst),
        .npu_axi_arvalid(npu_arvalid),
        .npu_axi_arready(npu_arready),
        .npu_axi_rid    (npu_rid),
        .npu_axi_rdata  (npu_rdata),
        .npu_axi_rresp  (npu_rresp),
        .npu_axi_rlast  (npu_rlast),
        .npu_axi_rvalid (npu_rvalid),
        .npu_axi_rready (npu_rready),
        
        // DNPU interface
        .dnpu_axi_awid  (dnpu_awid),
        .dnpu_axi_awaddr(dnpu_awaddr),
        .dnpu_axi_awlen (dnpu_awlen),
        .dnpu_axi_awsize(dnpu_awsize),
        .dnpu_axi_awburst(dnpu_awburst),
        .dnpu_axi_awvalid(dnpu_awvalid),
        .dnpu_axi_awready(dnpu_awready),
        .dnpu_axi_wdata (dnpu_wdata),
        .dnpu_axi_wstrb (dnpu_wstrb),
        .dnpu_axi_wlast (dnpu_wlast),
        .dnpu_axi_wvalid(dnpu_wvalid),
        .dnpu_axi_wready(dnpu_wready),
        .dnpu_axi_bid   (dnpu_bid),
        .dnpu_axi_bresp (dnpu_bresp),
        .dnpu_axi_bvalid(dnpu_bvalid),
        .dnpu_axi_bready(dnpu_bready),
        .dnpu_axi_arid  (dnpu_arid),
        .dnpu_axi_araddr(dnpu_araddr),
        .dnpu_axi_arlen (dnpu_arlen),
        .dnpu_axi_arsize(dnpu_arsize),
        .dnpu_axi_arburst(dnpu_arburst),
        .dnpu_axi_arvalid(dnpu_arvalid),
        .dnpu_axi_arready(dnpu_arready),
        .dnpu_axi_rid   (dnpu_rid),
        .dnpu_axi_rdata (dnpu_rdata),
        .dnpu_axi_rresp (dnpu_rresp),
        .dnpu_axi_rlast (dnpu_rlast),
        .dnpu_axi_rvalid(dnpu_rvalid),
        .dnpu_axi_rready(dnpu_rready),
        
        // Memory interface
        .mem_axi_awid   (),
        .mem_axi_awaddr (),
        .mem_axi_awlen  (),
        .mem_axi_awsize (),
        .mem_axi_awburst(),
        .mem_axi_awqos  (),
        .mem_axi_awvalid(),
        .mem_axi_awready(1'b1),
        .mem_axi_wdata  (),
        .mem_axi_wstrb  (),
        .mem_axi_wlast  (),
        .mem_axi_wvalid (),
        .mem_axi_wready (1'b1),
        .mem_axi_bid    ('0),
        .mem_axi_bresp  ('0),
        .mem_axi_bvalid ('0),
        .mem_axi_bready (),
        .mem_axi_arid   (),
        .mem_axi_araddr (),
        .mem_axi_arlen  (),
        .mem_axi_arsize (),
        .mem_axi_arburst(),
        .mem_axi_arqos  (),
        .mem_axi_arvalid(),
        .mem_axi_arready(1'b1),
        .mem_axi_rid    ('0),
        .mem_axi_rdata  ('0),
        .mem_axi_rresp  ('0),
        .mem_axi_rlast  ('0),
        .mem_axi_rvalid ('0),
        .mem_axi_rready ()
    );
    
    //=========================================================================
    // DDR5 Memory Controller
    //=========================================================================
    
    ddr5_controller ddr5_controller_inst (
        .clk            (clk_noc),
        .clk_ddr        (clk_ddr),
        .rst_n          (rst_mem_n),
        
        // AXI from NoC
        .s_axi_awid     ('0),
        .s_axi_awaddr   ('0),
        .s_axi_awlen    ('0),
        .s_axi_awsize   ('0),
        .s_axi_awburst  ('0),
        .s_axi_awqos    ('0),
        .s_axi_awvalid  ('0),
        .s_axi_awready  (),
        .s_axi_wdata    ('0),
        .s_axi_wstrb    ('0),
        .s_axi_wlast    ('0),
        .s_axi_wvalid   ('0),
        .s_axi_wready   (),
        .s_axi_bid      (),
        .s_axi_bresp    (),
        .s_axi_bvalid   (),
        .s_axi_bready   ('0),
        .s_axi_arid     ('0),
        .s_axi_araddr   ('0),
        .s_axi_arlen    ('0),
        .s_axi_arsize   ('0),
        .s_axi_arburst  ('0),
        .s_axi_arqos    ('0),
        .s_axi_arvalid  ('0),
        .s_axi_arready  (),
        .s_axi_rid      (),
        .s_axi_rdata    (),
        .s_axi_rresp    (),
        .s_axi_rlast    (),
        .s_axi_rvalid   (),
        .s_axi_rready   ('0),
        
        // DDR5 PHY
        .ddr_ck_p       (ddr_ck_p),
        .ddr_ck_n       (ddr_ck_n),
        .ddr_cs_n       (ddr_cs_n),
        .ddr_act_n      (ddr_act_n),
        .ddr_ca         (ddr_ca),
        .ddr_par        (ddr_par),
        .ddr_dq         (ddr_dq),
        .ddr_dqs_p      (ddr_dqs_p),
        .ddr_dqs_n      (ddr_dqs_n),
        .ddr_dm_n       (ddr_dm_n),
        .ddr_alert_n    (ddr_alert_n),
        
        .mem_status     (),
        .cal_complete   ()
    );
    
    //=========================================================================
    // Peripheral Subsystem
    //=========================================================================
    
    logic [31:0] periph_irq;
    
    periph_subsystem periph_subsystem_inst (
        .clk            (clk_periph),
        .rst_n          (rst_periph_n),
        
        // AXI from NoC
        .s_axi_awid     ('0),
        .s_axi_awaddr   ('0),
        .s_axi_awlen    ('0),
        .s_axi_awsize   ('0),
        .s_axi_awburst  ('0),
        .s_axi_awvalid  ('0),
        .s_axi_awready  (),
        .s_axi_wdata    ('0),
        .s_axi_wstrb    ('0),
        .s_axi_wlast    ('0),
        .s_axi_wvalid   ('0),
        .s_axi_wready   (),
        .s_axi_bid      (),
        .s_axi_bresp    (),
        .s_axi_bvalid   (),
        .s_axi_bready   ('0),
        .s_axi_arid     ('0),
        .s_axi_araddr   ('0),
        .s_axi_arlen    ('0),
        .s_axi_arsize   ('0),
        .s_axi_arburst  ('0),
        .s_axi_arvalid  ('0),
        .s_axi_arready  (),
        .s_axi_rid      (),
        .s_axi_rdata    (),
        .s_axi_rresp    (),
        .s_axi_rlast    (),
        .s_axi_rvalid   (),
        .s_axi_rready   ('0),
        
        // PCIe
        .pcie_txp       (pcie_txp),
        .pcie_txn       (pcie_txn),
        .pcie_rxp       (pcie_rxp),
        .pcie_rxn       (pcie_rxn),
        .pcie_ref_clk_p (pcie_ref_clk_p),
        .pcie_ref_clk_n (pcie_ref_clk_n),
        .pcie_rst_n     (pcie_rst_n),
        
        // USB4
        .usb4_txp       (usb4_txp),
        .usb4_txn       (usb4_txn),
        .usb4_rxp       (usb4_rxp),
        .usb4_rxn       (usb4_rxn),
        
        // Display
        .hdmi_txp       (hdmi_txp),
        .hdmi_txn       (hdmi_txn),
        .dp_txp         (dp_txp),
        .dp_txn         (dp_txn),
        
        // GPIO
        .gpio           (gpio),
        
        // I2C
        .i2c_sda        (i2c_sda),
        .i2c_scl        (i2c_scl),
        
        // SPI
        .spi_mosi       (spi_mosi),
        .spi_miso       (spi_miso),
        .spi_clk        (spi_clk),
        .spi_cs_n       (spi_cs_n),
        
        // UART
        .uart_tx        (uart_tx),
        .uart_rx        (uart_rx),
        
        // Ethernet
        .eth_txp        (eth_txp),
        .eth_txn        (eth_txn),
        .eth_rxp        (eth_rxp),
        .eth_rxn        (eth_rxn),
        .eth_ref_clk    (eth_ref_clk),
        
        // Interrupts
        .irq            (periph_irq)
    );
    
    //=========================================================================
    // CPU Complex Wrapper
    //=========================================================================
    
    cpu_complex cpu_complex_inst (
        .clk            (clk_cpu),
        .rst_n          (rst_cpu_n),
        
        // AXI interfaces to NoC
        .m_axi_awid     (cpu_awid),
        .m_axi_awaddr   (cpu_awaddr),
        .m_axi_awlen    (cpu_awlen),
        .m_axi_awsize   (cpu_awsize),
        .m_axi_awburst  (cpu_awburst),
        .m_axi_awqos    (cpu_awqos),
        .m_axi_awvalid  (cpu_awvalid),
        .m_axi_awready  (cpu_awready),
        .m_axi_wdata    (cpu_wdata),
        .m_axi_wstrb    (cpu_wstrb),
        .m_axi_wlast    (cpu_wlast),
        .m_axi_wvalid   (cpu_wvalid),
        .m_axi_wready   (cpu_wready),
        .m_axi_bid      (cpu_bid),
        .m_axi_bresp    (cpu_bresp),
        .m_axi_bvalid   (cpu_bvalid),
        .m_axi_bready   (cpu_bready),
        .m_axi_arid     (cpu_arid),
        .m_axi_araddr   (cpu_araddr),
        .m_axi_arlen    (cpu_arlen),
        .m_axi_arsize   (cpu_arsize),
        .m_axi_arburst  (cpu_arburst),
        .m_axi_arqos    (cpu_arqos),
        .m_axi_arvalid  (cpu_arvalid),
        .m_axi_arready  (cpu_arready),
        .m_axi_rid      (cpu_rid),
        .m_axi_rdata    (cpu_rdata),
        .m_axi_rresp    (cpu_rresp),
        .m_axi_rlast    (cpu_rlast),
        .m_axi_rvalid   (cpu_rvalid),
        .m_axi_rready   (cpu_rready),
        
        .irq_ext        (periph_irq[7:0]),
        .irq_timer      ('0),
        .irq_soft       ('0)
    );
    
    //=========================================================================
    // LED Status
    //=========================================================================
    
    always_ff @(posedge clk_ref or negedge rst_n) begin
        if (!rst_n) begin
            led <= 4'b0001;
        end else begin
            // Simple LED rotation for status
            led <= {led[2:0], led[3]};
        end
    end

endmodule
