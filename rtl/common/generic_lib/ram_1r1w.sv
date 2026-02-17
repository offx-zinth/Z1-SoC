//=============================================================================
// Module: ram_1r1w
// Description: Single-port RAM (1 read, 1 write) with optional byte enable
// Version: 1.0
//=============================================================================

module ram_1r1w #(
    parameter int DATA_WIDTH = 64,
    parameter int DEPTH      = 1024,
    parameter int BYTE_WIDTH = 8,
    parameter bit OUTPUT_REG = 1'b0,
    parameter bit INIT_FILE  = 0,
    parameter string INIT_FILENAME = ""
)(
    input  logic                        clk,
    input  logic                        rst_n,
    
    // Write port
    input  logic [$clog2(DEPTH)-1:0]    wr_addr,
    input  logic [DATA_WIDTH-1:0]       wr_data,
    input  logic                        wr_en,
    input  logic [DATA_WIDTH/BYTE_WIDTH-1:0] wr_strb,
    
    // Read port
    input  logic [$clog2(DEPTH)-1:0]    rd_addr,
    output logic [DATA_WIDTH-1:0]       rd_data,
    input  logic                        rd_en
);

    localparam int NUM_BYTES = DATA_WIDTH / BYTE_WIDTH;
    localparam int ADDR_WIDTH = $clog2(DEPTH);

    // Memory array (byte-addressable)
    logic [BYTE_WIDTH-1:0] mem [DEPTH * NUM_BYTES];

    // Initialize from file if specified
    generate
        if (INIT_FILE) begin : gen_init
            initial begin
                $readmemh(INIT_FILENAME, mem);
            end
        end
    endgenerate

    // Write logic with byte strobe
    always_ff @(posedge clk) begin
        if (wr_en) begin
            for (int i = 0; i < NUM_BYTES; i++) begin
                if (wr_strb[i]) begin
                    mem[wr_addr * NUM_BYTES + i] <= wr_data[i*BYTE_WIDTH +: BYTE_WIDTH];
                end
            end
        end
    end

    // Read logic
    logic [DATA_WIDTH-1:0] rd_data_comb;
    
    always_comb begin
        for (int i = 0; i < NUM_BYTES; i++) begin
            rd_data_comb[i*BYTE_WIDTH +: BYTE_WIDTH] = mem[rd_addr * NUM_BYTES + i];
        end
    end

    // Optional output register
    generate
        if (OUTPUT_REG) begin : gen_output_reg
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    rd_data <= '0;
                end else if (rd_en) begin
                    rd_data <= rd_data_comb;
                end
            end
        end else begin : gen_no_output_reg
            assign rd_data = rd_data_comb;
        end
    endgenerate

endmodule
