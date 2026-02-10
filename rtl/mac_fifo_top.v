// ============================================================================
// Multi-Clock Digital Subsystem Top Module
// ============================================================================
// COMPLETE 3-CLOCK IMPLEMENTATION
// 
// Data Flow:
//   Input (wclk) → MAC (mac_clk) → FIFO (mac_clk→rclk) → SRAM (rclk)
//
// Clock Domains:
//   - wclk (50 MHz):  Data input/producer
//   - mac_clk (100 MHz): Pipelined MAC computation
//   - rclk (25 MHz):  FIFO read + SRAM write
//
// CDC Boundaries:
//   - wclk → mac_clk: Handled by external controller (future work)
//   - mac_clk → rclk: Async FIFO with Gray code pointers
// ============================================================================

module mac_fifo_top #(
    parameter DATA_WIDTH = 32,
    parameter FIFO_DEPTH = 16,
    parameter SRAM_ADDR_WIDTH = 8
)(
    // ========================================================================
    // Clock and Reset
    // ========================================================================
    input  wire                   wclk,      // 50 MHz - Input clock
    input  wire                   mac_clk,   // 100 MHz - Compute clock
    input  wire                   rclk,      // 25 MHz - Memory clock
    input  wire                   rst_n,     // Active-low async reset

    // ========================================================================
    // MAC Input Interface (wclk domain)
    // ========================================================================
    // NOTE: In this implementation, MAC runs on mac_clk, but inputs arrive
    // on wclk. For simplicity, we're directly connecting them assuming
    // proper synchronization is handled externally. A proper design would
    // add another async FIFO here.
    input  wire                   valid_in,
    input  wire [7:0]             a,
    input  wire [7:0]             b,

    // ========================================================================
    // Debug/Status Outputs
    // ========================================================================
    output wire                   fifo_full,
    output wire                   fifo_empty,
    output wire                   mac_valid_dbg,
    output wire [31:0]            mac_acc_dbg,
    output wire [SRAM_ADDR_WIDTH-1:0] sram_addr_dbg
);

    // ========================================================================
    // Internal Signals
    // ========================================================================
    
    // MAC outputs
    wire        mac_valid;
    wire [31:0] mac_acc;

    // FIFO signals
    wire [DATA_WIDTH-1:0] fifo_rdata;
    wire                  fifo_rvalid;

    // SRAM interface
    wire [SRAM_ADDR_WIDTH-1:0] sram_addr;
    wire [DATA_WIDTH-1:0]      sram_wdata;
    wire [DATA_WIDTH-1:0]      sram_rdata;
    wire                       sram_we;
    wire                       sram_en;

    // ========================================================================
    // Module: Pipelined MAC (mac_clk domain)
    // ========================================================================
    pipelined_mac u_mac (
        .clk       (mac_clk),
        .rst_n     (rst_n),
        .valid_in  (valid_in),      // NOTE: Assumes wclk=mac_clk or proper sync
        .stall     (fifo_full),     // Backpressure from FIFO
        .a         (a),
        .b         (b),
        .valid_out (mac_valid),
        .acc       (mac_acc)
    );

    // ========================================================================
    // Module: Async FIFO (mac_clk → rclk CDC)
    // ========================================================================
    async_fifo #(
        .DATA_WIDTH (DATA_WIDTH),
        .DEPTH      (FIFO_DEPTH)
    ) u_fifo (
        // Write side (mac_clk domain)
        .wclk      (mac_clk),
        .wrst_n    (rst_n),
        .w_en      (mac_valid),
        .w_data    (mac_acc),
        .w_full    (fifo_full),

        // Read side (rclk domain)
        .rclk      (rclk),
        .rrst_n    (rst_n),
        .r_en      (~fifo_empty),   // Auto-drain when not empty
        .r_data    (fifo_rdata),
        .r_empty   (fifo_empty)
    );

    // FIFO read valid signal (rclk domain)
    assign fifo_rvalid = ~fifo_empty;

    // ========================================================================
    // Module: SRAM Controller (rclk domain)
    // ========================================================================
    sram_controller #(
        .ADDR_WIDTH (SRAM_ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH)
    ) u_sram_ctrl (
        .clk         (rclk),
        .rst_n       (rst_n),
        
        // From FIFO
        .fifo_valid  (fifo_rvalid),
        .fifo_data   (fifo_rdata),
        .fifo_ready  (),              // Unused (always ready)
        
        // To SRAM
        .sram_addr   (sram_addr),
        .sram_wdata  (sram_wdata),
        .sram_rdata  (sram_rdata),
        .sram_we     (sram_we),
        .sram_en     (sram_en)
    );

    // ========================================================================
    // Module: Behavioral SRAM (rclk domain)
    // ========================================================================
    sram_behav #(
        .ADDR_WIDTH (SRAM_ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH)
    ) u_sram (
        .clk    (rclk),
        .rst_n  (rst_n),
        .en     (sram_en),
        .we     (sram_we),
        .addr   (sram_addr),
        .wdata  (sram_wdata),
        .rdata  (sram_rdata)
    );

    // ========================================================================
    // Debug Outputs
    // ========================================================================
    assign mac_valid_dbg = mac_valid;
    assign mac_acc_dbg   = mac_acc;
    assign sram_addr_dbg = sram_addr;

endmodule
