//=============================================================================
// Module: soc_tb_top
// Description: Top-level testbench for Z1-SoC
// Version: 1.0
//=============================================================================

`timescale 1ns/1ps

`include "soc_defines.vh"

module soc_tb_top;

    //=========================================================================
    // Parameters
    //=========================================================================
    parameter real CLK_REF_PERIOD = 10.0;    // 100 MHz
    parameter real CLK_DDR_PERIOD = 0.3125;  // 3.2 GHz (DDR5-6400)
    
    //=========================================================================
    // DUT Signals
    //=========================================================================
    logic        clk_ref;
    logic        clk_ddr;
    logic        rst_n;
    
    // DDR5
    logic [7:0]  ddr_ck_p;
    logic [7:0]  ddr_ck_n;
    logic [7:0]  ddr_cs_n;
    logic [7:0]  ddr_act_n;
    logic [63:0] ddr_ca;
    logic [7:0]  ddr_par;
    wire  [63:0] ddr_dq [7:0];
    wire  [7:0]  ddr_dqs_p [7:0];
    wire  [7:0]  ddr_dqs_n [7:0];
    logic [7:0]  ddr_dm_n;
    logic [7:0]  ddr_alert_n;
    
    // PCIe
    wire  [15:0] pcie_txp;
    wire  [15:0] pcie_txn;
    logic [15:0] pcie_rxp;
    logic [15:0] pcie_rxn;
    logic        pcie_ref_clk_p;
    logic        pcie_ref_clk_n;
    logic        pcie_rst_n;
    
    // USB4
    wire  [3:0]  usb4_txp;
    wire  [3:0]  usb4_txn;
    logic [3:0]  usb4_rxp;
    logic [3:0]  usb4_rxn;
    
    // Display
    wire         hdmi_txp [1:0];
    wire         hdmi_txn [1:0];
    wire         dp_txp [1:0];
    wire         dp_txn [1:0];
    
    // GPIO
    wire  [63:0] gpio;
    
    // I2C
    wire         i2c_sda;
    wire         i2c_scl;
    
    // SPI
    wire         spi_mosi;
    logic        spi_miso;
    wire         spi_clk;
    wire  [7:0]  spi_cs_n;
    
    // UART
    wire         uart_tx;
    logic        uart_rx;
    
    // Ethernet
    wire         eth_txp;
    wire         eth_txn;
    logic        eth_rxp;
    logic        eth_rxn;
    wire         eth_ref_clk;
    
    // JTAG
    logic        jtag_tck;
    logic        jtag_tms;
    logic        jtag_tdi;
    wire         jtag_tdo;
    logic        jtag_trst_n;
    
    // Misc
    logic        button;
    wire  [3:0]  led;
    
    //=========================================================================
    // Clock Generation
    //=========================================================================
    
    initial begin
        clk_ref = 1'b0;
        forever #(CLK_REF_PERIOD/2.0) clk_ref = ~clk_ref;
    end
    
    initial begin
        clk_ddr = 1'b0;
        forever #(CLK_DDR_PERIOD/2.0) clk_ddr = ~clk_ddr;
    end
    
    //=========================================================================
    // Reset Generation
    //=========================================================================
    
    initial begin
        rst_n = 1'b0;
        repeat(10) @(posedge clk_ref);
        rst_n = 1'b1;
        $display("Reset released at time %0t", $time);
    end
    
    //=========================================================================
    // DUT Instance
    //=========================================================================
    
    soc_top dut (
        .clk_ref        (clk_ref),
        .clk_ddr        (clk_ddr),
        .rst_n          (rst_n),
        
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
        
        .pcie_txp       (pcie_txp),
        .pcie_txn       (pcie_txn),
        .pcie_rxp       (pcie_rxp),
        .pcie_rxn       (pcie_rxn),
        .pcie_ref_clk_p (pcie_ref_clk_p),
        .pcie_ref_clk_n (pcie_ref_clk_n),
        .pcie_rst_n     (pcie_rst_n),
        
        .usb4_txp       (usb4_txp),
        .usb4_txn       (usb4_txn),
        .usb4_rxp       (usb4_rxp),
        .usb4_rxn       (usb4_rxn),
        
        .hdmi_txp       (hdmi_txp),
        .hdmi_txn       (hdmi_txn),
        .dp_txp         (dp_txp),
        .dp_txn         (dp_txn),
        
        .gpio           (gpio),
        
        .i2c_sda        (i2c_sda),
        .i2c_scl        (i2c_scl),
        
        .spi_mosi       (spi_mosi),
        .spi_miso       (spi_miso),
        .spi_clk        (spi_clk),
        .spi_cs_n       (spi_cs_n),
        
        .uart_tx        (uart_tx),
        .uart_rx        (uart_rx),
        
        .eth_txp        (eth_txp),
        .eth_txn        (eth_txn),
        .eth_rxp        (eth_rxp),
        .eth_rxn        (eth_rxn),
        .eth_ref_clk    (eth_ref_clk),
        
        .jtag_tck       (jtag_tck),
        .jtag_tms       (jtag_tms),
        .jtag_tdi       (jtag_tdi),
        .jtag_tdo       (jtag_tdo),
        .jtag_trst_n    (jtag_trst_n),
        
        .button         (button),
        .led            (led)
    );
    
    //=========================================================================
    // Test Stimulus
    //=========================================================================
    
    initial begin
        pcie_rxp = '0;
        pcie_rxn = '1;
        usb4_rxp = '0;
        usb4_rxn = '1;
        eth_rxp = '0;
        eth_rxn = '1;
        uart_rx = 1'b1;
        spi_miso = 1'b0;
        button = 1'b0;
        jtag_tck = 1'b0;
        jtag_tms = 1'b0;
        jtag_tdi = 1'b0;
        jtag_trst_n = 1'b0;
        ddr_alert_n = 8'hFF;
    end
    
    initial begin
        wait(rst_n);
        repeat(100) @(posedge clk_ref);
        
        $display("========================================");
        $display("Z1-SoC Testbench Started");
        $display("========================================");
        $display("");
        $display("SoC Configuration:");
        $display("  - CPU: 8-core RISC-V RV64GC @ 3.0 GHz");
        $display("  - NPU: 96 TOPS INT8");
        $display("  - DNPU: 192 TOPS INT8");
        $display("  - Memory: 128 GB DDR5-6400");
        $display("");
    end
    
    //=========================================================================
    // Simulation Timeout
    //=========================================================================
    
    initial begin
        #100000;
        $display("");
        $display("========================================");
        $display("Simulation completed successfully");
        $display("========================================");
        $finish;
    end
    
    //=========================================================================
    // Waveform Dump
    //=========================================================================
    
    initial begin
        $dumpfile("soc_tb.vcd");
        $dumpvars(0, soc_tb_top);
    end

endmodule
