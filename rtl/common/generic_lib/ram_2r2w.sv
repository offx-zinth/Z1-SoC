//=============================================================================
// Module: ram_2r2w
// Description: Dual-port RAM (2 read, 2 write ports)
// Version: 1.0
//=============================================================================

module ram_2r2w #(
    parameter int DATA_WIDTH = 64,
    parameter int DEPTH      = 1024,
    parameter int BYTE_WIDTH = 8,
    parameter bit OUTPUT_REG = 1'b0
)(
    input  logic                        clk,
    input  logic                        rst_n,
    
    // Write port A
    input  logic [$clog2(DEPTH)-1:0]    wr_addr_a,
    input  logic [DATA_WIDTH-1:0]       wr_data_a,
    input  logic                        wr_en_a,
    input  logic [DATA_WIDTH/BYTE_WIDTH-1:0] wr_strb_a,
    
    // Read port A
    input  logic [$clog2(DEPTH)-1:0]    rd_addr_a,
    output logic [DATA_WIDTH-1:0]       rd_data_a,
    input  logic                        rd_en_a,
    
    // Write port B
    input  logic [$clog2(DEPTH)-1:0]    wr_addr_b,
    input  logic [DATA_WIDTH-1:0]       wr_data_b,
    input  logic                        wr_en_b,
    input  logic [DATA_WIDTH/BYTE_WIDTH-1:0] wr_strb_b,
    
    // Read port B
    input  logic [$clog2(DEPTH)-1:0]    rd_addr_b,
    output logic [DATA_WIDTH-1:0]       rd_data_b,
    input  logic                        rd_en_b,
    
    // Collision detection
    output logic                        collision
);

    localparam int NUM_BYTES = DATA_WIDTH / BYTE_WIDTH;
    localparam int ADDR_WIDTH = $clog2(DEPTH);

    // Memory array
    logic [BYTE_WIDTH-1:0] mem [DEPTH * NUM_BYTES];

    // Write port A
    always_ff @(posedge clk) begin
        if (wr_en_a) begin
            for (int i = 0; i < NUM_BYTES; i++) begin
                if (wr_strb_a[i]) begin
                    mem[wr_addr_a * NUM_BYTES + i] <= wr_data_a[i*BYTE_WIDTH +: BYTE_WIDTH];
                end
            end
        end
    end

    // Write port B
    always_ff @(posedge clk) begin
        if (wr_en_b) begin
            for (int i = 0; i < NUM_BYTES; i++) begin
                if (wr_strb_b[i]) begin
                    mem[wr_addr_b * NUM_BYTES + i] <= wr_data_b[i*BYTE_WIDTH +: BYTE_WIDTH];
                end
            end
        end
    end

    // Read port A
    logic [DATA_WIDTH-1:0] rd_data_a_comb;
    always_comb begin
        for (int i = 0; i < NUM_BYTES; i++) begin
            rd_data_a_comb[i*BYTE_WIDTH +: BYTE_WIDTH] = mem[rd_addr_a * NUM_BYTES + i];
        end
    end

    // Read port B
    logic [DATA_WIDTH-1:0] rd_data_b_comb;
    always_comb begin
        for (int i = 0; i < NUM_BYTES; i++) begin
            rd_data_b_comb[i*BYTE_WIDTH +: BYTE_WIDTH] = mem[rd_addr_b * NUM_BYTES + i];
        end
    end

    // Output registers
    generate
        if (OUTPUT_REG) begin : gen_output_reg
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    rd_data_a <= '0;
                    rd_data_b <= '0;
                end else begin
                    if (rd_en_a) rd_data_a <= rd_data_a_comb;
                    if (rd_en_b) rd_data_b <= rd_data_b_comb;
                end
            end
        end else begin : gen_no_output_reg
            assign rd_data_a = rd_data_a_comb;
            assign rd_data_b = rd_data_b_comb;
        end
    endgenerate

    // Collision detection (same address, both writing)
    assign collision = (wr_en_a && wr_en_b && (wr_addr_a == wr_addr_b));

endmodule
