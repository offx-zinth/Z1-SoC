//=============================================================================
// Module: sync_fifo
// Description: Synchronous FIFO with parameterizable depth and width
// Version: 1.0
//=============================================================================

module sync_fifo #(
    parameter int DATA_WIDTH = 64,
    parameter int DEPTH      = 16,
    parameter int ALMOST_FULL_THRESH = DEPTH - 2,
    parameter int ALMOST_EMPTY_THRESH = 2,
    parameter bit REGISTER_OUTPUT = 1'b0,
    parameter bit FALL_THROUGH = 1'b0
)(
    input  logic                    clk,
    input  logic                    rst_n,
    
    // Write interface
    input  logic [DATA_WIDTH-1:0]   wr_data,
    input  logic                    wr_en,
    output logic                    full,
    output logic                    almost_full,
    
    // Read interface
    output logic [DATA_WIDTH-1:0]   rd_data,
    input  logic                    rd_en,
    output logic                    empty,
    output logic                    almost_empty,
    
    // Status
    output logic [$clog2(DEPTH):0]  count,
    output logic                    overflow,
    output logic                    underflow
);

    localparam int ADDR_WIDTH = $clog2(DEPTH);
    localparam int PTR_WIDTH = ADDR_WIDTH + 1;

    logic [ADDR_WIDTH-1:0]  wr_addr, rd_addr;
    logic [PTR_WIDTH-1:0]   wr_ptr, rd_ptr, wr_ptr_next, rd_ptr_next;
    logic [DATA_WIDTH-1:0]  mem [DEPTH];
    logic [DATA_WIDTH-1:0]  rd_data_reg;
    
    // Write pointer
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) wr_ptr <= '0;
        else if (wr_en && !full) wr_ptr <= wr_ptr_next;
    end
    assign wr_ptr_next = wr_ptr + 1'b1;
    assign wr_addr = wr_ptr[ADDR_WIDTH-1:0];

    // Read pointer
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) rd_ptr <= '0;
        else if (rd_en && !empty) rd_ptr <= rd_ptr_next;
    end
    assign rd_ptr_next = rd_ptr + 1'b1;
    assign rd_addr = rd_ptr[ADDR_WIDTH-1:0];

    // Full/Empty
    assign full = (wr_ptr_next == {~rd_ptr[PTR_WIDTH-1], rd_ptr[PTR_WIDTH-2:0]});
    assign empty = (wr_ptr == rd_ptr);
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            almost_full <= 1'b0;
            almost_empty <= 1'b1;
            count <= '0;
        end else begin
            almost_full <= (count >= ALMOST_FULL_THRESH);
            almost_empty <= (count <= ALMOST_EMPTY_THRESH);
            case ({wr_en && !full, rd_en && !empty})
                2'b00: count <= count;
                2'b01: count <= count - 1'b1;
                2'b10: count <= count + 1'b1;
                2'b11: count <= count;
            endcase
        end
    end

    // Memory
    always_ff @(posedge clk) begin
        if (wr_en && !full) mem[wr_addr] <= wr_data;
    end
    always_ff @(posedge clk) begin
        if (rd_en && !empty) rd_data_reg <= mem[rd_addr];
    end
    
    generate
        if (FALL_THROUGH) assign rd_data = mem[rd_addr];
        else assign rd_data = rd_data_reg;
    endgenerate

    // Error flags
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            overflow <= 1'b0;
            underflow <= 1'b0;
        end else begin
            overflow <= wr_en && full;
            underflow <= rd_en && empty;
        end
    end

endmodule
