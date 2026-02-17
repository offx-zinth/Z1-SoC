//=============================================================================
// Module: soc_pkg.sv
// Description: SystemVerilog packages for Z1-SoC
// Version: 1.0
//
// Contains type definitions, enums, structs, and functions used throughout
// the SoC design.
//=============================================================================

package soc_pkg;

    //=========================================================================
    // Imports
    //=========================================================================
    import soc_defines_pkg::*;

    //=========================================================================
    // Basic Type Definitions
    //=========================================================================
    
    // Byte, halfword, word, dword types
    typedef logic [7:0]     byte_t;
    typedef logic [15:0]    hword_t;
    typedef logic [31:0]    word_t;
    typedef logic [63:0]    dword_t;
    typedef logic [127:0]   qword_t;
    typedef logic [255:0]   oword_t;
    typedef logic [511:0]   cache_line_t;

    // Address types
    typedef logic [47:0]    addr_t;
    typedef logic [47:0]    pa_t;
    typedef logic [47:0]    va_t;

    // Register types
    typedef logic [4:0]     reg_idx_t;
    typedef logic [7:0]     phys_reg_idx_t;
    typedef logic [7:0]     rob_idx_t;

    //=========================================================================
    // RISC-V Instruction Types
    //=========================================================================
    
    // Decoded instruction type
    typedef struct packed {
        logic [31:0]    instr;
        logic [6:0]     opcode;
        logic [4:0]     rd;
        logic [2:0]     funct3;
        logic [4:0]     rs1;
        logic [4:0]     rs2;
        logic [6:0]     funct7;
        logic           is_compressed;
        logic [15:0]    compressed_instr;
        
        // Immediate values (pre-decoded)
        logic [31:0]    imm_i;
        logic [31:0]    imm_s;
        logic [31:0]    imm_b;
        logic [31:0]    imm_u;
        logic [31:0]    imm_j;
        logic [31:0]    imm_csr;
        
        // Instruction classification
        instr_class_t   instr_class;
        instr_type_t    instr_type;
        logic           is_branch;
        logic           is_jump;
        logic           is_load;
        logic           is_store;
        logic           is_alu;
        logic           is_mul;
        logic           is_div;
        logic           is_fpu;
        logic           is_vector;
        logic           is_atomic;
        logic           is_csr;
        logic           is_system;
        logic           has_imm;
        logic           uses_rs1;
        logic           uses_rs2;
        logic           uses_rd;
        logic [1:0]     fp_fmt;         // FP format: 00=single, 01=double, 10=half
        logic [1:0]     fp_rm;          // FP rounding mode
    } decoded_instr_t;

    // Instruction classification enum
    typedef enum logic [3:0] {
        INSTR_CLASS_ALU,
        INSTR_CLASS_MUL,
        INSTR_CLASS_DIV,
        INSTR_CLASS_BRANCH,
        INSTR_CLASS_JUMP,
        INSTR_CLASS_LOAD,
        INSTR_CLASS_STORE,
        INSTR_CLASS_FPU,
        INSTR_CLASS_VECTOR,
        INSTR_CLASS_ATOMIC,
        INSTR_CLASS_CSR,
        INSTR_CLASS_SYSTEM,
        INSTR_CLASS_RESERVED
    } instr_class_t;

    // Instruction type enum (R/I/S/B/U/J)
    typedef enum logic [2:0] {
        INSTR_TYPE_R,
        INSTR_TYPE_I,
        INSTR_TYPE_S,
        INSTR_TYPE_B,
        INSTR_TYPE_U,
        INSTR_TYPE_J
    } instr_type_t;

    //=========================================================================
    // CPU Pipeline Structures
    //=========================================================================
    
    // Fetch stage output
    typedef struct packed {
        logic [63:0]    pc;
        logic [31:0]    instr;
        logic           is_compressed;
        logic [15:0]    compressed_instr;
        logic           valid;
        logic           exception;
        logic [3:0]     exception_code;
        logic [63:0]    exception_tval;
        logic [3:0]     branch_pred_taken;
        logic [63:0]    branch_pred_target;
    } fetch_pkt_t;

    // Decode stage output
    typedef struct packed {
        decoded_instr_t decoded;
        logic [63:0]    pc;
        logic           valid;
        logic           exception;
        logic [3:0]     exception_code;
        
        // Register read data
        logic [63:0]    rs1_data;
        logic [63:0]    rs2_data;
        logic           rs1_valid;
        logic           rs2_valid;
    } decode_pkt_t;

    // Rename stage output
    typedef struct packed {
        decoded_instr_t decoded;
        logic [63:0]    pc;
        logic           valid;
        
        // Physical register assignments
        logic [7:0]     phys_rd;
        logic [7:0]     phys_rs1;
        logic [7:0]     phys_rs2;
        logic           phys_rd_valid;
        
        // ROB index
        logic [7:0]     rob_idx;
        
        // Register values (from physical reg file or ROB)
        logic [63:0]    rs1_data;
        logic [63:0]    rs2_data;
        logic           rs1_ready;
        logic           rs2_ready;
    } rename_pkt_t;

    // Issue queue entry
    typedef struct packed {
        decoded_instr_t decoded;
        logic [63:0]    pc;
        logic [7:0]     phys_rd;
        logic [7:0]     phys_rs1;
        logic [7:0]     phys_rs2;
        logic [63:0]    rs1_data;
        logic [63:0]    rs2_data;
        logic           rs1_ready;
        logic           rs2_ready;
        logic [7:0]     rob_idx;
        logic           valid;
        logic           issued;
    } issue_q_entry_t;

    // Execute stage result
    typedef struct packed {
        logic [7:0]     phys_rd;
        logic [63:0]    result;
        logic           valid;
        logic           exception;
        logic [3:0]     exception_code;
        logic [63:0]    exception_tval;
        logic [7:0]     rob_idx;
        logic [63:0]    pc;
        
        // Branch info
        logic           branch_taken;
        logic           branch_mispred;
        logic [63:0]    branch_target;
    } ex_result_t;

    // ROB entry
    typedef struct packed {
        logic           valid;
        logic           ready;
        logic [63:0]    pc;
        logic [7:0]     phys_rd;
        logic [4:0]     arch_rd;
        logic           has_rd;
        logic [63:0]    result;
        logic           exception;
        logic [3:0]     exception_code;
        logic [63:0]    exception_tval;
        logic           branch_taken;
        logic [63:0]    branch_target;
        logic           branch_mispred;
    } rob_entry_t;

    //=========================================================================
    // Cache Structures
    //=========================================================================
    
    // Cache line tag store entry
    typedef struct packed {
        logic [`L1D_TAG_WIDTH-1:0]  tag;
        logic                       valid;
        logic                       dirty;
        logic [1:0]                 mesi_state;     // M, E, S, I
        logic                       lru_way;
        logic [1:0]                 coherence_state;
    } cache_tag_entry_t;

    // Cache request
    typedef struct packed {
        logic [63:0]    addr;
        logic [63:0]    wdata;
        logic [7:0]     wstrb;
        logic           write;
        logic           valid;
        logic [3:0]     size;           // Transaction size
        logic [7:0]     id;
        logic           cacheable;
        logic           privileged;
        logic [1:0]     bar;            // Barrier
    } cache_req_t;

    // Cache response
    typedef struct packed {
        logic [63:0]    rdata;
        logic           valid;
        logic           error;
        logic           cache_miss;
        logic [7:0]     id;
    } cache_resp_t;

    //=========================================================================
    // Memory Management Structures
    //=========================================================================
    
    // TLB entry
    typedef struct packed {
        logic [`VPN_WIDTH-1:0]   vpn;
        logic [`PPN_WIDTH-1:0]   ppn;
        logic                    valid;
        logic                    global;
        logic [1:0]              rsw;            // Reserved for software
        logic                    d;              // Dirty
        logic                    a;              // Accessed
        logic                    x;              // Execute
        logic                    w;              // Write
        logic                    r;              // Read
        logic [1:0]              privilege;      // U/S mode
        logic                    asid_valid;
        logic [15:0]             asid;
    } tlb_entry_t;

    // Page table entry (Sv48 format)
    typedef struct packed {
        logic [9:0]     reserved;
        logic [`PPN_WIDTH-1:0] ppn;
        logic [1:0]     rsw;
        logic           d;
        logic           a;
        logic           g;
        logic           u;
        logic           x;
        logic           w;
        logic           r;
        logic           v;
    } pte_t;

    //=========================================================================
    // NoC Structures
    //=========================================================================
    
    // NoC virtual channel
    typedef enum logic [2:0] {
        VC_REQUEST,
        VC_RESPONSE,
        VC_SNOOP,
        VC_DATA,
        VC_INVALID
    } noc_vc_t;

    // NoC flit types
    typedef enum logic [1:0] {
        FLIT_HEAD,
        FLIT_BODY,
        FLIT_TAIL,
        FLIT_HEAD_TAIL
    } noc_flit_type_t;

    // NoC header flit
    typedef struct packed {
        noc_vc_t        vc;
        noc_flit_type_t flit_type;
        logic [3:0]     src_x;
        logic [3:0]     src_y;
        logic [3:0]     dest_x;
        logic [3:0]     dest_y;
        logic [47:0]    addr;
        logic [7:0]     length;         // Number of body flits
        logic           write;
        logic [3:0]     size;
        logic [7:0]     id;
        logic [3:0]     qos;
        logic [15:0]    user;
    } noc_header_t;

    // NoC body flit
    typedef struct packed {
        noc_vc_t        vc;
        noc_flit_type_t flit_type;
        logic [511:0]   data;
        logic [63:0]    strb;
    } noc_body_t;

    //=========================================================================
    // AXI Structures
    //=========================================================================
    
    // AXI write address channel
    typedef struct packed {
        logic [7:0]     awid;
        logic [47:0]    awaddr;
        logic [7:0]     awlen;
        logic [2:0]     awsize;
        logic [1:0]     awburst;
        logic           awlock;
        logic [3:0]     awcache;
        logic [2:0]     awprot;
        logic [3:0]     awqos;
        logic [3:0]     awregion;
        logic [15:0]    awuser;
        logic           awvalid;
    } axi_aw_t;

    // AXI write data channel
    typedef struct packed {
        logic [63:0]    wdata;
        logic [7:0]     wstrb;
        logic           wlast;
        logic [15:0]    wuser;
        logic           wvalid;
    } axi_w_t;

    // AXI write response channel
    typedef struct packed {
        logic [7:0]     bid;
        logic [1:0]     bresp;
        logic [15:0]    buser;
        logic           bvalid;
    } axi_b_t;

    // AXI read address channel
    typedef struct packed {
        logic [7:0]     arid;
        logic [47:0]    araddr;
        logic [7:0]     arlen;
        logic [2:0]     arsize;
        logic [1:0]     arburst;
        logic           arlock;
        logic [3:0]     arcache;
        logic [2:0]     arprot;
        logic [3:0]     arqos;
        logic [3:0]     arregion;
        logic [15:0]    aruser;
        logic           arvalid;
    } axi_ar_t;

    // AXI read data channel
    typedef struct packed {
        logic [7:0]     rid;
        logic [63:0]    rdata;
        logic [1:0]     rresp;
        logic           rlast;
        logic [15:0]    ruser;
        logic           rvalid;
    } axi_r_t;

    // Complete AXI master interface
    typedef struct packed {
        axi_aw_t    aw;
        axi_w_t     w;
        logic       bready;
        axi_ar_t    ar;
        logic       rready;
    } axi_master_t;

    // Complete AXI slave interface
    typedef struct packed {
        logic       awready;
        logic       wready;
        axi_b_t     b;
        logic       arready;
        axi_r_t     r;
    } axi_slave_t;

    //=========================================================================
    // NPU Structures
    //=========================================================================
    
    // NPU command
    typedef struct packed {
        logic [63:0]    cmd_addr;
        logic [31:0]    cmd_data;
        logic [3:0]     cmd_op;         // Operation type
        logic           cmd_valid;
        logic [15:0]    tensor_id;
        logic [31:0]    tensor_rows;
        logic [31:0]    tensor_cols;
        logic [2:0]     data_type;      // 0=INT8, 1=INT16, 2=FP16, 3=BF16, 4=FP32
        logic           sparse;         // Use sparse computing
    } npu_cmd_t;

    // NPU status
    typedef struct packed {
        logic           busy;
        logic           done;
        logic           error;
        logic [31:0]    cycles;
        logic [31:0]    ops_completed;
        logic [63:0]    bytes_processed;
    } npu_status_t;

    // Tensor engine configuration
    typedef struct packed {
        logic [15:0]    m_dim;          // Matrix M dimension
        logic [15:0]    n_dim;          // Matrix N dimension
        logic [15:0]    k_dim;          // Matrix K dimension
        logic [2:0]     data_type;
        logic           accumulate;     // Accumulate results
        logic           activate;       // Apply activation
        logic [3:0]     activation_type;
    } tensor_config_t;

    //=========================================================================
    // DNPU Structures
    //=========================================================================
    
    // DNPU command
    typedef struct packed {
        logic [63:0]    cmd_addr;
        logic [31:0]    cmd_data;
        logic [3:0]     cmd_op;
        logic           cmd_valid;
        logic [15:0]    model_id;
        logic [15:0]    layer_id;
        logic [9:0]     num_heads;      // Number of attention heads
        logic [15:0]    seq_len;        // Sequence length
        logic [15:0]    hidden_dim;     // Hidden dimension
        logic           sparse_enable;
    } dnpu_cmd_t;

    // Attention configuration
    typedef struct packed {
        logic [9:0]     num_heads;
        logic [15:0]    head_dim;
        logic [15:0]    seq_len_q;      // Query sequence length
        logic [15:0]    seq_len_kv;     // Key/Value sequence length
        logic [2:0]     data_type;
        logic           causal_mask;    // Apply causal mask
        logic           use_rotary;     // Use rotary positional embedding
        logic           dropout;        // Apply dropout
        logic [7:0]     dropout_rate;
    } attention_config_t;

    // DNPU status
    typedef struct packed {
        logic           busy;
        logic           done;
        logic           error;
        logic [31:0]    cycles;
        logic [63:0]    ops_completed;
        logic [31:0]    tokens_processed;
        logic           kv_cache_full;
        logic [31:0]    kv_cache_usage;
    } dnpu_status_t;

    //=========================================================================
    // DDR Controller Structures
    //=========================================================================
    
    // DDR command
    typedef struct packed {
        logic [7:0]     channel;
        logic [31:0]    row;
        logic [3:0]     bank_group;
        logic [1:0]     bank;
        logic [9:0]     column;
        logic           write;
        logic [63:0]    wdata;
        logic [7:0]     wstrb;
        logic           valid;
        logic [3:0]     qos;
    } ddr_cmd_t;

    // DDR response
    typedef struct packed {
        logic [7:0]     channel;
        logic [63:0]    rdata;
        logic           valid;
        logic           error;
        logic           ecc_error;
    } ddr_resp_t;

    //=========================================================================
    // Power Management Structures
    //=========================================================================
    
    // Power domain states
    typedef enum logic [2:0] {
        PD_OFF,
        PD_RETENTION,
        PD_SLEEP,
        PD_STANDBY,
        PD_ACTIVE
    } power_state_t;

    // Clock configuration
    typedef struct packed {
        logic           clk_enable;
        logic           clk_div_enable;
        logic [7:0]     clk_div_ratio;
        logic           pll_bypass;
        logic           pll_power_down;
    } clock_config_t;

    // Power domain configuration
    typedef struct packed {
        power_state_t   state;
        logic           power_switch;
        logic           isolation_enable;
        logic           retention_enable;
        clock_config_t  clk_cfg;
        logic [7:0]     voltage_level;  // Voltage level index
    } power_domain_cfg_t;

    //=========================================================================
    // Utility Functions
    //=========================================================================

    // Function to check if address is cacheable
    function automatic logic is_cacheable(input logic [47:0] addr);
        // DDR memory region is cacheable
        if (addr >= 48'h0000_0000_0000 && addr < 48'h0010_0000_0000) begin
            return 1'b1;
        end
        return 1'b0;
    endfunction

    // Function to extract cache index
    function automatic logic [15:0] get_cache_index(
        input logic [47:0] addr,
        input integer index_width
    );
        return addr[12 +: index_width];
    endfunction

    // Function to extract cache tag
    function automatic logic [47:0] get_cache_tag(
        input logic [47:0] addr,
        input integer index_width
    );
        return addr >> (12 + index_width);
    endfunction

    // Function to calculate DDR channel from address
    function automatic logic [2:0] get_ddr_channel(input logic [47:0] addr);
        // Interleave on cache line boundaries
        return addr[6 +: 3];
    endfunction

    // Function to count set bits
    function automatic integer count_ones(input logic [63:0] val);
        integer i;
        integer count;
        begin
            count = 0;
            for (i = 0; i < 64; i = i + 1) begin
                if (val[i]) count = count + 1;
            end
            return count;
        end
    endfunction

    // Function to find first set bit (one-hot encoding)
    function automatic logic [5:0] find_first_set(input logic [63:0] val);
        integer i;
        begin
            find_first_set = 6'd0;
            for (i = 0; i < 64; i = i + 1) begin
                if (val[i]) begin
                    find_first_set = i[5:0];
                    break;
                end
            end
        end
    endfunction

    // Function to generate one-hot from binary
    function automatic logic [63:0] bin_to_onehot(input logic [5:0] bin);
        if (bin == 6'd0) begin
            return 64'd1;
        end else begin
            return (64'd1 << bin);
        end
    endfunction

    // Function to compute parity
    function automatic logic compute_parity(input logic [63:0] data);
        logic parity;
        integer i;
        begin
            parity = 1'b0;
            for (i = 0; i < 64; i = i + 1) begin
                parity = parity ^ data[i];
            end
            return parity;
        end
    endfunction

    // Function to compute ECC (SECDED) for 64-bit data
    function automatic logic [7:0] compute_ecc_secded(input logic [63:0] data);
        // Hamming(72,64) code - generates 8 bits of ECC
        logic [7:0] ecc;
        begin
            // ECC bit 0: parity of bits 0,1,3,4,6,8,10,11,13,15,17,19,21,23,25,27,29,31,33,35,37,39,41,43,45,47,49,51,53,55,57,59,61,63
            ecc[0] = ^(data & 64'h5555_5555_5555_5555);
            // Additional ECC bits computed similarly (simplified)
            ecc[1] = ^(data & 64'h3333_3333_3333_3333);
            ecc[2] = ^(data & 64'h0F0F_0F0F_0F0F_0F0F);
            ecc[3] = ^(data & 64'h00FF_00FF_00FF_00FF);
            ecc[4] = ^(data & 64'h0000_FFFF_0000_FFFF);
            ecc[5] = ^(data & 64'h0000_0000_FFFF_FFFF);
            ecc[6] = ^data;  // Overall parity
            ecc[7] = 1'b0;   // Reserved
            return ecc;
        end
    endfunction

endpackage : soc_pkg

//=============================================================================
// Separate package for defines (for hierarchical reference)
//=============================================================================
package soc_defines_pkg;

    // Re-export all defines from the header file
    // This package serves as a namespace for global parameters

endpackage : soc_defines_pkg
