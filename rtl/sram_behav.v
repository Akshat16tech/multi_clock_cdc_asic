// ============================================================================
// Behavioral SRAM Model
// ============================================================================
// Single-port synchronous SRAM for MAC result storage
// Compatible with both simulation and synthesis
// ============================================================================

module sram_behav #(
    parameter ADDR_WIDTH = 8,   // 256 words
    parameter DATA_WIDTH = 32   // 32-bit accumulator results
)(
    input  wire                     clk,
    input  wire                     rst_n,
    
    // Control signals
    input  wire                     en,      // Chip enable
    input  wire                     we,      // Write enable (1=write, 0=read)
    
    // Data interface
    input  wire [ADDR_WIDTH-1:0]    addr,
    input  wire [DATA_WIDTH-1:0]    wdata,
    output reg  [DATA_WIDTH-1:0]    rdata
);

    // ========================================================================
    // Memory Array
    // ========================================================================
    reg [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];

    // ========================================================================
    // Synchronous Read/Write
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rdata <= {DATA_WIDTH{1'b0}};
        end else if (en) begin
            if (we) begin
                // Write operation
                mem[addr] <= wdata;
                rdata <= {DATA_WIDTH{1'b0}};  // Clear read data on write
            end else begin
                // Read operation
                rdata <= mem[addr];
            end
        end
    end

    // ========================================================================
    // Optional: Initialize memory to zero (for simulation)
    // ========================================================================
    integer i;
    initial begin
        for (i = 0; i < (1<<ADDR_WIDTH); i = i + 1) begin
            mem[i] = {DATA_WIDTH{1'b0}};
        end
    end

endmodule
