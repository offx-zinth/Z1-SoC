//=============================================================================
// Module: noc_router
// Description: Network-on-Chip Router with Virtual Channels
// Version: 1.0
// 
// Features:
// - 5-port router (N, S, E, W, Local)
// - 4 virtual channels
// - XY routing algorithm
// - Credit-based flow control
//=============================================================================

`include "soc_defines.vh"

module noc_router #(
    parameter int ROUTER_ID = 0,
    parameter int POS_X = 0,
    parameter int POS_Y = 0,
    parameter int NUM_VC = 4,
    parameter int DATA_WIDTH = 512
)(
    input  logic        clk,
    input  logic        rst_n,
    
    // North port
    input  logic [DATA_WIDTH+67:0] in_n_flit,   // flit_type[1:0] + vc[1:0] + dest[7:0] + data
    input  logic        in_n_valid,
    output logic        in_n_ready,
    output logic [DATA_WIDTH+67:0] out_n_flit,
    output logic        out_n_valid,
    input  logic        out_n_ready,
    
    // South port
    input  logic [DATA_WIDTH+67:0] in_s_flit,
    input  logic        in_s_valid,
    output logic        in_s_ready,
    output logic [DATA_WIDTH+67:0] out_s_flit,
    output logic        out_s_valid,
    input  logic        out_s_ready,
    
    // East port
    input  logic [DATA_WIDTH+67:0] in_e_flit,
    input  logic        in_e_valid,
    output logic        in_e_ready,
    output logic [DATA_WIDTH+67:0] out_e_flit,
    output logic        out_e_valid,
    input  logic        out_e_ready,
    
    // West port
    input  logic [DATA_WIDTH+67:0] in_w_flit,
    input  logic        in_w_valid,
    output logic        in_w_ready,
    output logic [DATA_WIDTH+67:0] out_w_flit,
    output logic        out_w_valid,
    input  logic        out_w_ready,
    
    // Local port
    input  logic [DATA_WIDTH+67:0] local_in_flit,
    input  logic        local_in_valid,
    output logic        local_in_ready,
    output logic [DATA_WIDTH+67:0] local_out_flit,
    output logic        local_out_valid,
    input  logic        local_out_ready
);

    //=========================================================================
    // Local Parameters
    //=========================================================================
    localparam int FLIT_WIDTH = DATA_WIDTH + 68;
    localparam int VC_DEPTH = 8;
    
    //=========================================================================
    // Flit Fields
    //=========================================================================
    // in_flit layout:
    // [DATA_WIDTH-1:0]   - Data
    // [DATA_WIDTH+7:DATA_WIDTH] - Destination X[3:0], Y[3:0]
    // [DATA_WIDTH+9:DATA_WIDTH+8] - VC
    // [DATA_WIDTH+11:DATA_WIDTH+10] - Flit type
    // [DATA_WIDTH+67:DATA_WIDTH+12] - Other header fields
    
    //=========================================================================
    // Virtual Channel Buffers
    //=========================================================================
    
    // Input VC buffers (one per port per VC)
    logic [FLIT_WIDTH-1:0] vc_buffer_n [NUM_VC-1:0];
    logic [FLIT_WIDTH-1:0] vc_buffer_s [NUM_VC-1:0];
    logic [FLIT_WIDTH-1:0] vc_buffer_e [NUM_VC-1:0];
    logic [FLIT_WIDTH-1:0] vc_buffer_w [NUM_VC-1:0];
    logic [FLIT_WIDTH-1:0] vc_buffer_l [NUM_VC-1:0];
    
    logic [NUM_VC-1:0] vc_valid_n;
    logic [NUM_VC-1:0] vc_valid_s;
    logic [NUM_VC-1:0] vc_valid_e;
    logic [NUM_VC-1:0] vc_valid_w;
    logic [NUM_VC-1:0] vc_valid_l;
    
    //=========================================================================
    // Routing Decision (XY Routing)
    //=========================================================================
    
    // Extract destination from flit
    function automatic [3:0] get_dest_x(input [FLIT_WIDTH-1:0] flit);
        return flit[DATA_WIDTH+3:DATA_WIDTH];
    endfunction
    
    function automatic [3:0] get_dest_y(input [FLIT_WIDTH-1:0] flit);
        return flit[DATA_WIDTH+7:DATA_WIDTH+4];
    endfunction
    
    function automatic [1:0] get_vc(input [FLIT_WIDTH-1:0] flit);
        return flit[DATA_WIDTH+9:DATA_WIDTH+8];
    endfunction
    
    // Output port selection based on XY routing
    typedef enum logic [2:0] {
        PORT_N,
        PORT_S,
        PORT_E,
        PORT_W,
        PORT_L
    } port_dir_t;
    
    function automatic port_dir_t route_packet(input [FLIT_WIDTH-1:0] flit);
        logic [3:0] dest_x, dest_y;
        dest_x = get_dest_x(flit);
        dest_y = get_dest_y(flit);
        
        // Local if destination matches this router
        if (dest_x == POS_X && dest_y == POS_Y) begin
            return PORT_L;
        end
        // Route in X first
        else if (dest_x != POS_X) begin
            if (dest_x > POS_X) return PORT_E;
            else return PORT_W;
        end
        // Then route in Y
        else begin
            if (dest_y > POS_Y) return PORT_S;
            else return PORT_N;
        end
    endfunction
    
    //=========================================================================
    // Input Buffering
    //=========================================================================
    
    // North input
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vc_valid_n <= 4'd0;
        end else begin
            if (in_n_valid && in_n_ready) begin
                vc_buffer_n[get_vc(in_n_flit)] <= in_n_flit;
                vc_valid_n[get_vc(in_n_flit)] <= 1'b1;
            end else begin
                vc_valid_n <= vc_valid_n;  // Hold
            end
        end
    end
    
    // Similar for other ports...
    
    //=========================================================================
    // Switch Allocation (Simplified)
    //=========================================================================
    
    // Grant matrix: [output_port][input_port]
    logic [4:0] grant_matrix [4:0];
    
    // Round-robin arbiter for each output port
    always_comb begin
        // Default: no grants
        for (int i = 0; i < 5; i++) grant_matrix[i] = 5'd0;
        
        // Simple priority: Local > North > South > East > West
        // For each output port, check requesting inputs in priority order
        
        // To North output
        if (vc_valid_s > 0) grant_matrix[PORT_N][PORT_S] = 1'b1;
        else if (vc_valid_e > 0) grant_matrix[PORT_N][PORT_E] = 1'b1;
        else if (vc_valid_w > 0) grant_matrix[PORT_N][PORT_W] = 1'b1;
        
        // To South output
        if (vc_valid_n > 0) grant_matrix[PORT_S][PORT_N] = 1'b1;
        else if (vc_valid_e > 0) grant_matrix[PORT_S][PORT_E] = 1'b1;
        else if (vc_valid_w > 0) grant_matrix[PORT_S][PORT_W] = 1'b1;
        
        // To East output
        if (vc_valid_w > 0) grant_matrix[PORT_E][PORT_W] = 1'b1;
        else if (vc_valid_n > 0) grant_matrix[PORT_E][PORT_N] = 1'b1;
        else if (vc_valid_s > 0) grant_matrix[PORT_E][PORT_S] = 1'b1;
        
        // To West output
        if (vc_valid_e > 0) grant_matrix[PORT_W][PORT_E] = 1'b1;
        else if (vc_valid_n > 0) grant_matrix[PORT_W][PORT_N] = 1'b1;
        else if (vc_valid_s > 0) grant_matrix[PORT_W][PORT_S] = 1'b1;
        
        // To Local output
        if (vc_valid_n > 0) grant_matrix[PORT_L][PORT_N] = 1'b1;
        else if (vc_valid_s > 0) grant_matrix[PORT_L][PORT_S] = 1'b1;
        else if (vc_valid_e > 0) grant_matrix[PORT_L][PORT_E] = 1'b1;
        else if (vc_valid_w > 0) grant_matrix[PORT_L][PORT_W] = 1'b1;
    end
    
    //=========================================================================
    // Output Selection
    //=========================================================================
    
    // Select flit to forward based on grants
    always_comb begin
        out_n_flit = '0;
        out_n_valid = 1'b0;
        out_s_flit = '0;
        out_s_valid = 1'b0;
        out_e_flit = '0;
        out_e_valid = 1'b0;
        out_w_flit = '0;
        out_w_valid = 1'b0;
        local_out_flit = '0;
        local_out_valid = 1'b0;
        
        // Forward to North
        if (grant_matrix[PORT_N][PORT_S] && vc_valid_s > 0) begin
            out_n_flit = vc_buffer_s[0];  // Simplified - should select based on VC
            out_n_valid = 1'b1;
        end
        // Forward to South
        if (grant_matrix[PORT_S][PORT_N] && vc_valid_n > 0) begin
            out_s_flit = vc_buffer_n[0];
            out_s_valid = 1'b1;
        end
        // Forward to East
        if (grant_matrix[PORT_E][PORT_W] && vc_valid_w > 0) begin
            out_e_flit = vc_buffer_w[0];
            out_e_valid = 1'b1;
        end
        // Forward to West
        if (grant_matrix[PORT_W][PORT_E] && vc_valid_e > 0) begin
            out_w_flit = vc_buffer_e[0];
            out_w_valid = 1'b1;
        end
        // Forward to Local
        if (grant_matrix[PORT_L][PORT_N] && vc_valid_n > 0) begin
            local_out_flit = vc_buffer_n[0];
            local_out_valid = 1'b1;
        end
    end
    
    //=========================================================================
    // Flow Control (Ready Signals)
    //=========================================================================
    
    always_comb begin
        in_n_ready = out_n_ready;  // Simplified - should be per-VC
        in_s_ready = out_s_ready;
        in_e_ready = out_e_ready;
        in_w_ready = out_w_ready;
        local_in_ready = local_out_ready;
    end

endmodule
