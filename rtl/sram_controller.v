// ============================================================================
// SRAM Controller
// ============================================================================
// Manages write operations from FIFO to SRAM
// Runs in rclk domain (25 MHz memory clock)
// Auto-increments write address
// ============================================================================

module sram_controller #(
    parameter ADDR_WIDTH = 8,    // 256 word address space
    parameter DATA_WIDTH = 32    // 32-bit MAC results
)(
    input  wire                     clk,
    input  wire                     rst_n,

    // Interface from FIFO (in rclk domain)
    input  wire                     fifo_valid,   // Data available from FIFO
    input  wire [DATA_WIDTH-1:0]    fifo_data,    // Data from FIFO
    output wire                     fifo_ready,   // Always ready (no backpressure)

    // SRAM interface
    output reg  [ADDR_WIDTH-1:0]    sram_addr,
    output reg  [DATA_WIDTH-1:0]    sram_wdata,
    input  wire [DATA_WIDTH-1:0]    sram_rdata,
    output reg                      sram_we,
    output reg                      sram_en
);

    // ========================================================================
    // Auto-incrementing write address
    // ========================================================================
    reg [ADDR_WIDTH-1:0] write_addr;

    // Always ready to accept data from FIFO
    assign fifo_ready = 1'b1;

    // ========================================================================
    // Write Address Counter
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            write_addr <= {ADDR_WIDTH{1'b0}};
        end else if (fifo_valid) begin
            write_addr <= write_addr + {{(ADDR_WIDTH-1){1'b0}}, 1'b1};
        end
    end

    // ========================================================================
    // SRAM Control Logic
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sram_addr  <= {ADDR_WIDTH{1'b0}};
            sram_wdata <= {DATA_WIDTH{1'b0}};
            sram_we    <= 1'b0;
            sram_en    <= 1'b0;
        end else begin
            sram_en    <= fifo_valid;       // Enable SRAM when data available
            sram_we    <= fifo_valid;       // Write enable
            sram_addr  <= write_addr;       // Current write address
            sram_wdata <= fifo_data;        // Data from FIFO
        end
    end

endmodule
