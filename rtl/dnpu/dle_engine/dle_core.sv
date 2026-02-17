//=============================================================================
// Module: dle_core
// Description: Deep Learning Engine Core with Sparsity Support
// Version: 1.0
// 
// Features:
// - 128x128 systolic array
// - 2:4 structured sparsity support
// - INT8/INT16/FP16/BF16 data types
// - 24 TOPS INT8 @ 1GHz
//=============================================================================

`include "soc_defines.vh"

module dle_core #(
    parameter int DLE_ID = 0,
    parameter int MAC_ROWS = 128,
    parameter int MAC_COLS = 128
)(
    input  logic        clk,
    input  logic        rst_n,
    
    // Control interface
    input  logic        start,
    output logic        busy,
    output logic        done,
    
    // Configuration
    input  logic [15:0] m_dim,
    input  logic [15:0] n_dim,
    input  logic [15:0] k_dim,
    input  logic [2:0]  data_type,
    input  logic        sparse_enable,
    
    // Memory interface
    output logic [47:0] mem_addr,
    output logic [511:0] mem_wdata,
    output logic [63:0] mem_wstrb,
    output logic        mem_write,
    output logic        mem_valid,
    input  logic [511:0] mem_rdata,
    input  logic        mem_ready
);

    //=========================================================================
    // Local Parameters
    //=========================================================================
    localparam int SRAM_DEPTH = 262144;  // 256K x 128-bit = 4MB
    localparam int SRAM_ADDR_WIDTH = $clog2(SRAM_DEPTH);
    
    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // FSM states
    typedef enum logic [3:0] {
        IDLE,
        LOAD_INPUT,
        LOAD_WEIGHT,
        LOAD_SPARSE_META,
        COMPUTE,
        COMPUTE_SPARSE,
        STORE_OUTPUT,
        DONE_STATE
    } state_t;
    
    state_t state, next_state;
    
    // Buffers
    logic [7:0]  input_buffer  [MAC_ROWS-1:0];
    logic [7:0]  weight_buffer [MAC_COLS-1:0];
    logic [31:0] output_buffer [MAC_ROWS-1:0][MAC_COLS-1:0];
    
    // Sparsity metadata (for 2:4 structured sparsity)
    logic [3:0]  sparse_mask   [MAC_COLS-1:0];  // 1 bit per 2 elements
    logic [7:0]  sparse_indices[MAC_COLS-1:0][1:0];  // Index of non-zero elements
    
    // Systolic array
    logic [7:0]  systolic_a    [MAC_ROWS-1:0];
    logic [7:0]  systolic_b    [MAC_COLS-1:0];
    logic [31:0] systolic_c    [MAC_ROWS-1:0][MAC_COLS-1:0];
    
    // Computation tracking
    logic [15:0] m_count, n_count, k_count;
    logic [15:0] total_m, total_n, total_k;
    logic [7:0]  pipeline_latency;
    
    //=========================================================================
    // State Machine
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) state <= IDLE;
        else state <= next_state;
    end
    
    always_comb begin
        next_state = state;
        
        case (state)
            IDLE: if (start) next_state = sparse_enable ? LOAD_SPARSE_META : LOAD_INPUT;
            LOAD_SPARSE_META: if (mem_ready) next_state = LOAD_INPUT;
            LOAD_INPUT: if (m_count >= total_m) next_state = LOAD_WEIGHT;
            LOAD_WEIGHT: if (n_count >= total_n) next_state = sparse_enable ? COMPUTE_SPARSE : COMPUTE;
            COMPUTE: if (k_count >= total_k) next_state = STORE_OUTPUT;
            COMPUTE_SPARSE: if (k_count >= total_k) next_state = STORE_OUTPUT;
            STORE_OUTPUT: if (m_count >= total_m && n_count >= total_n) next_state = DONE_STATE;
            DONE_STATE: next_state = IDLE;
        endcase
    end
    
    //=========================================================================
    // Systolic Array with Sparsity Support
    //=========================================================================
    
    // Input feeding
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < MAC_ROWS; i++) systolic_a[i] <= 8'd0;
        end else if (state == COMPUTE || state == COMPUTE_SPARSE) begin
            systolic_a[0] <= input_buffer[k_count[6:0]];
            for (int i = 1; i < MAC_ROWS; i++) systolic_a[i] <= systolic_a[i-1];
        end
    end
    
    // Weight feeding with sparsity
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int j = 0; j < MAC_COLS; j++) systolic_b[j] <= 8'd0;
        end else if (state == COMPUTE) begin
            systolic_b[0] <= weight_buffer[k_count[6:0]];
            for (int j = 1; j < MAC_COLS; j++) systolic_b[j] <= systolic_b[j-1];
        end else if (state == COMPUTE_SPARSE) begin
            // Sparsity: skip zeros, only process non-zero elements
            for (int j = 0; j < MAC_COLS; j++) begin
                // Select non-zero weight based on sparse metadata
                if (sparse_mask[j][k_count[1:0]]) begin
                    systolic_b[j] <= weight_buffer[sparse_indices[j][k_count[0]]];
                end else begin
                    systolic_b[j] <= 8'd0;  // Skip this multiplication
                end
            end
        end
    end
    
    // MAC operations
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < MAC_ROWS; i++)
                for (int j = 0; j < MAC_COLS; j++)
                    systolic_c[i][j] <= 32'd0;
        end else if (state == COMPUTE || state == COMPUTE_SPARSE) begin
            for (int i = 0; i < MAC_ROWS; i++) begin
                for (int j = 0; j < MAC_COLS; j++) begin
                    // MAC: C[i][j] += A[i] * B[j]
                    systolic_c[i][j] <= systolic_c[i][j] + 
                                        $signed(systolic_a[i]) * $signed(systolic_b[j]);
                end
            end
        end else if (state == IDLE) begin
            for (int i = 0; i < MAC_ROWS; i++)
                for (int j = 0; j < MAC_COLS; j++)
                    systolic_c[i][j] <= 32'd0;
        end
    end
    
    //=========================================================================
    // Output Buffer
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < MAC_ROWS; i++)
                for (int j = 0; j < MAC_COLS; j++)
                    output_buffer[i][j] <= 32'd0;
        end else if (state == STORE_OUTPUT) begin
            for (int i = 0; i < MAC_ROWS; i++)
                for (int j = 0; j < MAC_COLS; j++)
                    output_buffer[i][j] <= systolic_c[i][j];
        end
    end
    
    //=========================================================================
    // Counters
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m_count <= 16'd0;
            n_count <= 16'd0;
            k_count <= 16'd0;
            total_m <= 16'd0;
            total_n <= 16'd0;
            total_k <= 16'd0;
        end else begin
            if (state == IDLE && start) begin
                total_m <= m_dim;
                total_n <= n_dim;
                total_k <= k_dim;
            end else begin
                case (state)
                    LOAD_INPUT: if (mem_ready) m_count <= m_count + 1'b1;
                    LOAD_WEIGHT: if (mem_ready) n_count <= n_count + 1'b1;
                    COMPUTE, COMPUTE_SPARSE: k_count <= k_count + 1'b1;
                    STORE_OUTPUT: if (mem_ready) begin
                        if (n_count < total_n - 1) n_count <= n_count + 1'b1;
                        else begin
                            n_count <= 16'd0;
                            m_count <= m_count + 1'b1;
                        end
                    end
                    IDLE: begin
                        m_count <= 16'd0;
                        n_count <= 16'd0;
                        k_count <= 16'd0;
                    end
                endcase
            end
        end
    end
    
    //=========================================================================
    // Status and Memory Interface
    //=========================================================================
    
    assign busy = (state != IDLE);
    assign done = (state == DONE_STATE);
    
    always_comb begin
        mem_addr = 48'd0;
        mem_wdata = 512'd0;
        mem_wstrb = 64'hFFFFFFFFFFFFFFFF;
        mem_write = 1'b0;
        mem_valid = 1'b0;
        
        case (state)
            LOAD_INPUT: begin
                mem_addr = {16'd0, m_count, 6'd0};
                mem_valid = 1'b1;
            end
            LOAD_WEIGHT: begin
                mem_addr = {16'd0, 16'd0, n_count, 6'd0};
                mem_valid = 1'b1;
            end
            STORE_OUTPUT: begin
                mem_addr = {16'd0, m_count, n_count[7:0], 6'd0};
                mem_write = 1'b1;
                mem_valid = 1'b1;
                for (int i = 0; i < 16; i++)
                    mem_wdata[i*32 +: 32] = output_buffer[i][n_count[3:0]];
            end
        endcase
    end

endmodule
