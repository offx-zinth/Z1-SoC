//=============================================================================
// Module: soc_defines.vh
// Description: Global defines and macros for Z1-SoC
// Version: 1.0
// 
// Copyright (c) 2024 Z1-SoC Project
// Commercial-grade RTL implementation
//=============================================================================

`ifndef SOC_DEFINES_VH
`define SOC_DEFINES_VH

//-----------------------------------------------------------------------------
// SoC Version Information
//-----------------------------------------------------------------------------
`define SOC_VERSION_MAJOR    4'd1
`define SOC_VERSION_MINOR    4'd0
`define SOC_VERSION_PATCH    4'd0
`define SOC_REVISION         32'h0001_0000

//-----------------------------------------------------------------------------
// Global Parameters
//-----------------------------------------------------------------------------
// Data widths
`define DATA_WIDTH           64
`define DATA_WIDTH_BYTES     (`DATA_WIDTH/8)
`define ADDR_WIDTH           48
`define BYTE_WIDTH           8

// Instruction widths
`define INSTR_WIDTH          32
`define INSTR_WIDTH_BYTES    4
`define INSTR_COMP_WIDTH     16

// Cache line width
`define CACHE_LINE_WIDTH     512
`define CACHE_LINE_BYTES     (`CACHE_LINE_WIDTH/8)
`define CACHE_LINE_BEATS     (`CACHE_LINE_WIDTH/`DATA_WIDTH)

//-----------------------------------------------------------------------------
// CPU Core Parameters
//-----------------------------------------------------------------------------
`define CPU_NUM_CORES        8
`define CPU_CORE_ID_WIDTH    $clog2(`CPU_NUM_CORES)

// Pipeline stages
`define IF_STAGE_CYCLES      2
`define ID_STAGE_CYCLES      1
`define REN_STAGE_CYCLES     1
`define ISSUE_STAGE_CYCLES   1
`define EX_STAGE_CYCLES      1
`define WB_STAGE_CYCLES      1

// Issue/Retire widths
`define ISSUE_WIDTH          6
`define RETIRE_WIDTH         8

// ROB and Register File
`define ROB_ENTRIES          256
`define ROB_IDX_WIDTH        $clog2(`ROB_ENTRIES)
`define PHYS_REG_COUNT       384
`define PHYS_REG_IDX_WIDTH   $clog2(`PHYS_REG_COUNT)
`define ARCH_REG_COUNT       32
`define ARCH_REG_IDX_WIDTH   5

// Load/Store Queue
`define LQ_ENTRIES           64
`define SQ_ENTRIES           48

// Branch Prediction
`define BTB_ENTRIES          8192
`define BTB_INDEX_WIDTH      $clog2(`BTB_ENTRIES)
`define RAS_ENTRIES          32
`define BHT_ENTRIES          16384

//-----------------------------------------------------------------------------
// Cache Parameters
//-----------------------------------------------------------------------------
// L1 I-Cache
`define L1I_SIZE_KB          64
`define L1I_WAYS             4
`define L1I_SETS             (`L1I_SIZE_KB*1024/(`CACHE_LINE_BYTES*`L1I_WAYS))
`define L1I_INDEX_WIDTH      $clog2(`L1I_SETS)
`define L1I_TAG_WIDTH        (`ADDR_WIDTH - `L1I_INDEX_WIDTH - $clog2(`CACHE_LINE_BYTES))

// L1 D-Cache
`define L1D_SIZE_KB          64
`define L1D_WAYS             8
`define L1D_SETS             (`L1D_SIZE_KB*1024/(`CACHE_LINE_BYTES*`L1D_WAYS))
`define L1D_INDEX_WIDTH      $clog2(`L1D_SETS)
`define L1D_TAG_WIDTH        (`ADDR_WIDTH - `L1D_INDEX_WIDTH - $clog2(`CACHE_LINE_BYTES))

// L2 Cache (per 2-core cluster)
`define L2_SIZE_KB           2048
`define L2_WAYS              16
`define L2_SETS              (`L2_SIZE_KB*1024/(`CACHE_LINE_BYTES*`L2_WAYS))
`define L2_INDEX_WIDTH       $clog2(`L2_SETS)
`define L2_TAG_WIDTH         (`ADDR_WIDTH - `L2_INDEX_WIDTH - $clog2(`CACHE_LINE_BYTES))

// L3 Cache (shared)
`define L3_SIZE_KB           32768
`define L3_WAYS              32
`define L3_SETS              (`L3_SIZE_KB*1024/(`CACHE_LINE_BYTES*`L3_WAYS))
`define L3_INDEX_WIDTH       $clog2(`L3_SETS)
`define L3_TAG_WIDTH         (`ADDR_WIDTH - `L3_INDEX_WIDTH - $clog2(`CACHE_LINE_BYTES))

//-----------------------------------------------------------------------------
// TLB Parameters
//-----------------------------------------------------------------------------
`define ITLB_ENTRIES         64
`define DTLB_ENTRIES         64
`define L2TLB_ENTRIES        1024
`define TLB_WAYS             4

// Virtual/Physical Address
`define VA_WIDTH             48
`define PA_WIDTH             48
`define VPN_WIDTH            (`VA_WIDTH - 12)
`define PPN_WIDTH            (`PA_WIDTH - 12)
`define PAGE_OFFSET_WIDTH    12
`define PAGE_SIZE            4096

//-----------------------------------------------------------------------------
// NPU Parameters
//-----------------------------------------------------------------------------
`define NPU_NUM_TENSOR_CORES 4
`define NPU_MAC_DIM          128
`define NPU_SRAM_SIZE_KB     16384     // 16MB per NPU
`define NPU_TOPS_INT8        96
`define NPU_TOPS_INT16       48

// Per Tensor Core
`define TC_MAC_ROWS          128
`define TC_MAC_COLS          128
`define TC_SRAM_SIZE_KB      4096      // 4MB per TC
`define TC_TOPS              24

//-----------------------------------------------------------------------------
// DNPU Parameters  
//-----------------------------------------------------------------------------
`define DNPU_NUM_ENGINES     8
`define DNPU_MAC_DIM         128
`define DNPU_SRAM_SIZE_KB    32768     // 32MB per DNPU
`define DNPU_TOPS_INT8       192
`define DNPU_TOPS_INT16      96

// Per DLE
`define DLE_MAC_ROWS         128
`define DLE_MAC_COLS         128
`define DLE_SRAM_SIZE_KB     4096      // 4MB per DLE
`define DLE_TOPS             24

// Transformer acceleration
`define DNPU_ATTENTION_HEADS 64
`define DNPU_KV_CACHE_KB     8192      // 8MB KV-Cache

//-----------------------------------------------------------------------------
// Memory Parameters
//-----------------------------------------------------------------------------
`define DDR_CHANNELS         8
`define DDR_CHANNEL_WIDTH    64        // 64-bit data per channel
`define DDR_BURST_LENGTH     16
`define DDR_SPEED_MT         6400
`define DDR_TOTAL_GB         128

// Bandwidth calculations
`define DDR_BANDWIDTH_GBPS   (`DDR_CHANNELS * `DDR_SPEED_MT * (`DDR_CHANNEL_WIDTH/8) / 1000)

//-----------------------------------------------------------------------------
// NoC Parameters
//-----------------------------------------------------------------------------
`define NOC_MESH_ROWS        4
`define NOC_MESH_COLS        4
`define NOC_DATA_WIDTH       512
`define NOC_VC_COUNT         4
`define NOC_VC_DEPTH         8
`define NOC_FLIT_WIDTH       (`NOC_DATA_WIDTH + 32)  // Data + Header

//-----------------------------------------------------------------------------
// AXI Parameters
//-----------------------------------------------------------------------------
`define AXI_ID_WIDTH         8
`define AXI_ADDR_WIDTH       `ADDR_WIDTH
`define AXI_DATA_WIDTH       `DATA_WIDTH
`define AXI_STRB_WIDTH       (`AXI_DATA_WIDTH/8)
`define AXI_LEN_WIDTH        8
`define AXI_SIZE_WIDTH       3
`define AXI_BURST_WIDTH      2
`define AXI_LOCK_WIDTH       1
`define AXI_CACHE_WIDTH      4
`define AXI_PROT_WIDTH       3
`define AXI_QOS_WIDTH        4
`define AXI_REGION_WIDTH     4
`define AXI_USER_WIDTH       16
`define AXI_RESP_WIDTH       2

//-----------------------------------------------------------------------------
// Peripheral Base Addresses
//-----------------------------------------------------------------------------
`define ADDR_BOOT_ROM        48'h0100_0000_0000
`define ADDR_BOOT_ROM_SIZE   48'h0010_0000
`define ADDR_LOCAL_SRAM      48'h0100_0100_0000
`define ADDR_LOCAL_SRAM_SIZE 48'h0010_0000
`define ADDR_NPU_REGS        48'h0200_0000_0000
`define ADDR_NPU_REGS_SIZE   48'h0001_0000_0000
`define ADDR_DNPU_REGS       48'h0300_0000_0000
`define ADDR_DNPU_REGS_SIZE  48'h0001_0000_0000
`define ADDR_PERIPH          48'h0400_0000_0000
`define ADDR_PERIPH_SIZE     48'h0000_0010_0000

//-----------------------------------------------------------------------------
// Clock and Reset
//-----------------------------------------------------------------------------
`define CLK_CPU_FREQ_MHZ     3000
`define CLK_NPU_FREQ_MHZ     1000
`define CLK_DNPU_FREQ_MHZ    1000
`define CLK_NOC_FREQ_MHZ     1000
`define CLK_DDR_FREQ_MHZ     3200      // DDR = 6400 MT/s

//-----------------------------------------------------------------------------
// Utility Macros
//-----------------------------------------------------------------------------
// Bit manipulation
`define BIT(n)               (1 << (n))
`define BITS(h,l)            ((1 << ((h)-(l)+1)) - 1)
`define MASK(h,l)            (`BITS(h,l) << (l))
`define EXTRACT(val,h,l)     (((val) >> (l)) & `BITS(h,l))
`define INSERT(val,ins,h,l)  (((val) & ~`MASK(h,l)) | (((ins) & `BITS(h,l)) << (l)))

// Width calculation
`define CLOG2(x)             $clog2(x)
`define CEIL_DIV(a,b)        (((a) + (b) - 1) / (b))
`define ALIGN_UP(a,b)        (`CEIL_DIV(a,b) * (b))

// Memory calculation
`define KB(x)                ((x) * 1024)
`define MB(x)                ((x) * 1024 * 1024)
`define GB(x)                ((x) * 1024 * 1024 * 1024)

// Timing
`define FREQ_TO_PERIOD_NS(f) (1000.0 / (f))
`define NS_TO_PERIOD_PS(n)   ((n) * 1000)

//-----------------------------------------------------------------------------
// Synthesis Directives
//-----------------------------------------------------------------------------
`ifdef SYNTHESIS
`define SYNTH_COMPAT
`else
`define ASSERT(expr)         assert(expr)
`define COVER(expr)          cover(expr)
`endif

// Clock gating cell instance
`define CLOCK_GATE(clk, en, gated_clk) \
    clock_gate u_cg_``gated_clk ( \
        .clk_in    (clk), \
        .clk_en    (en), \
        .test_en   (1'b0), \
        .clk_out   (gated_clk) \
    );

// Reset synchronizer
`define RESET_SYNC(rst_n, clk, rst_sync_n) \
    reset_sync u_rst_sync_``rst_sync_n ( \
        .rst_n_in  (rst_n), \
        .clk       (clk), \
        .rst_n_out (rst_sync_n) \
    );

//-----------------------------------------------------------------------------
// RISC-V Specific Defines
//-----------------------------------------------------------------------------
// Privilege modes
`define PRIV_USER            2'b00
`define PRIV_SUPERVISOR      2'b01
`define PRIV_HYPERVISOR      2'b10
`define PRIV_MACHINE         2'b11

// Instruction opcodes
`define OPCODE_LOAD          7'b0000011
`define OPCODE_LOAD_FP       7'b0000111
`define OPCODE_CUSTOM_0      7'b0001011
`define OPCODE_MISC_MEM      7'b0001111
`define OPCODE_OP_IMM        7'b0010011
`define OPCODE_AUIPC         7'b0010111
`define OPCODE_OP_IMM_32     7'b0011011
`define OPCODE_STORE         7'b0100011
`define OPCODE_STORE_FP      7'b0100111
`define OPCODE_CUSTOM_1      7'b0101011
`define OPCODE_AMO           7'b0101111
`define OPCODE_OP            7'b0110011
`define OPCODE_LUI           7'b0110111
`define OPCODE_OP_32         7'b0111011
`define OPCODE_MADD          7'b1000011
`define OPCODE_MSUB          7'b1000111
`define OPCODE_NMSUB         7'b1001011
`define OPCODE_NMADD         7'b1001111
`define OPCODE_OP_FP         7'b1010011
`define OPCODE_OP_V          7'b1010111
`define OPCODE_CUSTOM_2      7'b1011011
`define OPCODE_BRANCH        7'b1100011
`define OPCODE_JALR          7'b1100111
`define OPCODE_RESERVED      7'b1101011
`define OPCODE_JAL           7'b1101111
`define OPCODE_SYSTEM        7'b1110011
`define OPCODE_CUSTOM_3      7'b1110111

// Exception codes
`define EXC_INSTR_MISALIGN   4'd0
`define EXC_INSTR_ACCESS     4'd1
`define EXC_ILLEGAL_INSTR    4'd2
`define EXC_BREAKPOINT       4'd3
`define EXC_LOAD_MISALIGN    4'd4
`define EXC_LOAD_ACCESS      4'd5
`define EXC_STORE_MISALIGN   4'd6
`define EXC_STORE_ACCESS     4'd7
`define EXC_ECALL_USER       4'd8
`define EXC_ECALL_SUPER      4'd9
`define EXC_ECALL_HYPER      4'd10
`define EXC_ECALL_MACHINE    4'd11
`define EXC_INSTR_PAGE       4'd12
`define EXC_LOAD_PAGE        4'd13
`define EXC_STORE_PAGE       4'd15

// CSR addresses (selected)
`define CSR_MSTATUS          12'h300
`define CSR_MISA             12'h301
`define CSR_MEDELEG          12'h302
`define CSR_MIDELEG          12'h303
`define CSR_MIE              12'h304
`define CSR_MTVEC            12'h305
`define CSR_MCOUNTEREN       12'h306
`define CSR_MSTATUSH         12'h310
`define CSR_MSCRATCH         12'h340
`define CSR_MEPC             12'h341
`define CSR_MCAUSE           12'h342
`define CSR_MTVAL            12'h343
`define CSR_MIP              12'h344
`define CSR_PMPCFG0          12'h3A0
`define CSR_PMPADDR0         12'h3B0
`define CSR_MCYCLE           12'hB00
`define CSR_MINSTRET         12'hB02
`define CSR_MCYCLEH          12'hB80
`define CSR_MINSTRETH        12'hB82

`endif // SOC_DEFINES_VH
