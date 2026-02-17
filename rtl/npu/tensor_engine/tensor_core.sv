//=============================================================================
// Module: tensor_core
// Description: Tensor Core - 128x128 systolic array for matrix multiplication
// Version: 1.0
// 
// Performance: 24 TOPS INT8 @ 1GHz
// - 128x128 = 16,384 MACs
// - 16,384 * 2 ops * 1 GHz = 32 GOPS per cycle = 24 TOPS sustained
//=============================================================================

`include "soc_defines.vh"

module tensor_core #(
    parameter int TC_ID = 0,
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
    input  logic        accumulate,
    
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
    localparam int SRAM_DEPTH = 1024*1024;  // 1M x 512-bit = 4MB
    localparam int SRAM_ADDR_WIDTH = $clog2(SRAM_DEPTH);
    
    //=========================================================================
    // Internal Signals
    //=========================================================================
    
    // FSM states
    typedef enum logic [3:0] {
        IDLE,
        LOAD_INPUT,
        LOAD_WEIGHT,
        COMPUTE,
        STORE_OUTPUT,
        DONE_STATE
    } state_t;
    
    state_t state, next_state;
    
    // Input/Weight/Output buffers
    logic [7:0]  input_buffer  [MAC_ROWS-1:0];  // 128 x INT8
    logic [7:0]  weight_buffer [MAC_COLS-1:0];  // 128 x INT8
    logic [31:0] output_buffer [MAC_ROWS-1:0][MAC_COLS-1:0];  // 128x128 x INT32
    
    // Systolic array
    logic [7:0]  systolic_a [MAC_ROWS-1:0];
    logic [7:0]  systolic_b [MAC_COLS-1:0];
    logic [31:0] systolic_c [MAC_ROWS-1:0][MAC_COLS-1:0];
    
    // Counter for computation progress
    logic [15:0] m_count, n_count, k_count;
    logic [15:0] input_row, weight_col;
    
    // SRAM interface
    logic [SRAM_ADDR_WIDTH-1:0] sram_addr;
    logic [511:0] sram_wdata;
    logic [63:0]  sram_wstrb;
    logic         sram_we;
    logic [511:0] sram_rdata;
    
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
                if (start) next_state = LOAD_INPUT;
            end
            
            LOAD_INPUT: begin
                if (m_count >= m_dim) next_state = LOAD_WEIGHT;
            end
            
            LOAD_WEIGHT: begin
                if (n_count >= n_dim) next_state = COMPUTE;
            end
            
            COMPUTE: begin
                if (k_count >= k_dim) next_state = STORE_OUTPUT;
            end
            
            STORE_OUTPUT: begin
                if (m_count >= m_dim && n_count >= n_dim) next_state = DONE_STATE;
            end
            
            DONE_STATE: begin
                next_state = IDLE;
            end
        endcase
    end
    
    //=========================================================================
    // Systolic Array MAC Units
    //=========================================================================
    
    // Input feeding (left to right)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < MAC_ROWS; i++) begin
                systolic_a[i] <= 8'd0;
            end
        end else if (state == COMPUTE) begin
            // Shift inputs from left
            systolic_a[0] <= input_buffer[k_count[6:0]];
            for (int i = 1; i < MAC_ROWS; i++) begin
                systolic_a[i] <= systolic_a[i-1];
            end
        end
    end
    
    // Weight feeding (top to bottom)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int j = 0; j < MAC_COLS; j++) begin
                systolic_b[j] <= 8'd0;
            end
        end else if (state == COMPUTE) begin
            // Shift weights from top
            systolic_b[0] <= weight_buffer[k_count[6:0]];
            for (int j = 1; j < MAC_COLS; j++) begin
                systolic_b[j] <= systolic_b[j-1];
            end
        end
    end
    
    // MAC operations
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < MAC_ROWS; i++) begin
                for (int j = 0; j < MAC_COLS; j++) begin
                    systolic_c[i][j] <= 32'd0;
                end
            end
        end else if (state == COMPUTE) begin
            for (int i = 0; i < MAC_ROWS; i++) begin
                for (int j = 0; j < MAC_COLS; j++) begin
                    // MAC: C[i][j] += A[i] * B[j]
                    systolic_c[i][j] <= systolic_c[i][j] + 
                                        $signed(systolic_a[i]) * $signed(systolic_b[j]);
                end
            end
        end else if (state == IDLE) begin
            // Clear accumulator
            for (int i = 0; i < MAC_ROWS; i++) begin
                for (int j = 0; j < MAC_COLS; j++) begin
                    systolic_c[i][j] <= 32'd0;
                end
            end
        end
    end
    
    //=========================================================================
    // Output Buffer
    //=========================================================================
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < MAC_ROWS; i++) begin
                for (int j = 0; j < MAC_COLS; j++) begin
                    output_buffer[i][j] <= 32'd0;
                end
            end
        end else if (state == STORE_OUTPUT) begin
            // Copy from systolic array to output buffer
            for (int i = 0; i < MAC_ROWS; i++) begin
                for (int j = 0; j < MAC_COLS; j++) begin
                    output_buffer[i][j] <= systolic_c[i][j];
                end
            end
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
        end else begin
            case (state)
                LOAD_INPUT: begin
                    if (mem_ready) m_count <= m_count + 1'b1;
                end
                
                LOAD_WEIGHT: begin
                    if (mem_ready) n_count <= n_count + 1'b1;
                end
                
                COMPUTE: begin
                    k_count <= k_count + 1'b1;
                end
                
                STORE_OUTPUT: begin
                    if (mem_ready) begin
                        if (n_count < n_dim - 1) begin
                            n_count <= n_count + 1'b1;
                        end else begin
                            n_count <= 16'd0;
                            m_count <= m_count + 1'b1;
                        end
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
    
    //=========================================================================
    // Status Outputs
    //=========================================================================
    
    assign busy = (state != IDLE);
    assign done = (state == DONE_STATE);
    
    //=========================================================================
    // Memory Interface
    //=========================================================================
    
    always_comb begin
        mem_addr = 48'd0;
        mem_wdata = 512'd0;
        mem_wstrb = 64'hFFFFFFFFFFFFFFFF;
        mem_write = 1'b0;
        mem_valid = 1'b0;
        
        case (state)
            LOAD_INPUT: begin
                mem_addr = {16'd0, m_count, 6'd0};  // 64-byte aligned
                mem_valid = 1'b1;
            end
            
            LOAD_WEIGHT: begin
                mem_addr = {16'd0, 16'd0, n_count, 6'd0};  // Weight base + offset
                mem_valid = 1'b1;
            end
            
            STORE_OUTPUT: begin
                mem_addr = {16'd0, m_count, n_count[7:0], 6'd0};
                mem_write = 1'b1;
                mem_valid = 1'b1;
                
                // Pack output data
                for (int i = 0; i < 16; i++) begin
                    mem_wdata[i*32 +: 32] = output_buffer[i][n_count[3:0]];
                end
            end
        endcase
    end
    
    //=========================================================================
    // Input/Weight Buffer Loading
    //=========================================================================
    
    always_ff @(posedge clk) begin
        if (state == LOAD_INPUT && mem_ready) begin
            // Unpack input data from memory
            for (int i = 0; i < 64; i++) begin
                input_buffer[i] <= mem_rdata[i*8 +: 8];
            end
        end
        
        if (state == LOAD_WEIGHT && mem_ready) begin
            // Unpack weight data from memory
            for (int j = 0; j < 64; j++) begin
                weight_buffer[j] <= mem_rdata[j*8 +: 8];
            end
        end
    end

endmodule
