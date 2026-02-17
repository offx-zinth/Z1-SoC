//=============================================================================
// Module: async_fifo
// Description: Asynchronous FIFO with Gray code pointer synchronization
// Version: 1.0
//=============================================================================

module async_fifo #(
    parameter int DATA_WIDTH = 64,
    parameter int DEPTH      = 16
)(
    input  logic                    wr_clk,
    input  logic                    wr_rst_n,
    input  logic                    rd_clk,
    input  logic                    rd_rst_n,
    
    // Write interface
    input  logic [DATA_WIDTH-1:0]   wr_data,
    input  logic                    wr_en,
    output logic                    full,
    
    // Read interface
    output logic [DATA_WIDTH-1:0]   rd_data,
    input  logic                    rd_en,
    output logic                    empty
);

    localparam int ADDR_WIDTH = $clog2(DEPTH);
    localparam int PTR_WIDTH = ADDR_WIDTH + 1;

    logic [ADDR_WIDTH-1:0]  wr_addr, rd_addr;
    logic [PTR_WIDTH-1:0]   wr_ptr, rd_ptr;
    logic [PTR_WIDTH-1:0]   wr_ptr_gray, rd_ptr_gray;
    logic [PTR_WIDTH-1:0]   wr_ptr_gray_sync, rd_ptr_gray_sync;
    logic [PTR_WIDTH-1:0]   wr_ptr_sync, rd_ptr_sync;
    logic [DATA_WIDTH-1:0]  mem [DEPTH];

    // Binary to Gray conversion
    function automatic [PTR_WIDTH-1:0] bin2gray(input [PTR_WIDTH-1:0] bin);
        bin2gray = bin ^ (bin >> 1);
    endfunction

    // Gray to Binary conversion
    function automatic [PTR_WIDTH-1:0] gray2bin(input [PTR_WIDTH-1:0] gray);
        logic [PTR_WIDTH-1:0] bin;
        integer i;
        begin
            bin[PTR_WIDTH-1] = gray[PTR_WIDTH-1];
            for (i = PTR_WIDTH-2; i >= 0; i = i - 1)
                bin[i] = gray[i] ^ bin[i+1];
            gray2bin = bin;
        end
    endfunction

    // Write domain
    always_ff @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            wr_ptr <= '0;
            wr_ptr_gray <= '0;
        end else if (wr_en && !full) begin
            wr_ptr <= wr_ptr + 1'b1;
            wr_ptr_gray <= bin2gray(wr_ptr + 1'b1);
        end
    end
    assign wr_addr = wr_ptr[ADDR_WIDTH-1:0];

    // Read domain
    always_ff @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            rd_ptr <= '0;
            rd_ptr_gray <= '0;
        end else if (rd_en && !empty) begin
            rd_ptr <= rd_ptr + 1'b1;
            rd_ptr_gray <= bin2gray(rd_ptr + 1'b1);
        end
    end
    assign rd_addr = rd_ptr[ADDR_WIDTH-1:0];

    // Synchronize read pointer to write domain
    logic [PTR_WIDTH-1:0] rd_ptr_gray_d1, rd_ptr_gray_d2;
    always_ff @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            rd_ptr_gray_d1 <= '0;
            rd_ptr_gray_d2 <= '0;
        end else begin
            rd_ptr_gray_d1 <= rd_ptr_gray;
            rd_ptr_gray_d2 <= rd_ptr_gray_d1;
        end
    end
    assign wr_ptr_sync = gray2bin(rd_ptr_gray_d2);

    // Synchronize write pointer to read domain
    logic [PTR_WIDTH-1:0] wr_ptr_gray_d1, wr_ptr_gray_d2;
    always_ff @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            wr_ptr_gray_d1 <= '0;
            wr_ptr_gray_d2 <= '0;
        end else begin
            wr_ptr_gray_d1 <= wr_ptr_gray;
            wr_ptr_gray_d2 <= wr_ptr_gray_d1;
        end
    end
    assign rd_ptr_sync = gray2bin(wr_ptr_gray_d2);

    // Full/Empty calculation
    assign full = (bin2gray(wr_ptr + 1'b1) == {~rd_ptr_gray_d2[PTR_WIDTH-1], rd_ptr_gray_d2[PTR_WIDTH-2:0]});
    assign empty = (wr_ptr_gray_d2 == rd_ptr_gray);

    // Memory
    always_ff @(posedge wr_clk) begin
        if (wr_en && !full) mem[wr_addr] <= wr_data;
    end
    
    // Read with output register
    logic [DATA_WIDTH-1:0] rd_data_reg;
    always_ff @(posedge rd_clk) begin
        if (rd_en && !empty) rd_data_reg <= mem[rd_addr];
    end
    assign rd_data = rd_data_reg;

endmodule
