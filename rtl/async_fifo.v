// ============================================================================
// Asynchronous FIFO with Gray Code Pointers
// ============================================================================
// FIXED: All SystemVerilog constructs ('0) replaced with Verilog-2001
// Compatible with Yosys synthesis for sky130
// ============================================================================

module async_fifo #(
    parameter DATA_WIDTH = 16,
    parameter DEPTH      = 16   // MUST be power of 2
)(
    // Write domain (wclk - 50 MHz producer)
    input                      wclk,
    input                      wrst_n,
    input                      w_en,
    input  [DATA_WIDTH-1:0]    w_data,
    output                     w_full,

    // Read domain (mac_clk - 100 MHz consumer)
    input                      rclk,
    input                      rrst_n,
    input                      r_en,
    output reg [DATA_WIDTH-1:0] r_data,
    output                     r_empty
);

    // ========================================================================
    // Parameters
    // ========================================================================
    localparam ADDR_WIDTH = $clog2(DEPTH);
    localparam PTR_WIDTH  = ADDR_WIDTH + 1;  // +1 bit for full/empty distinction

    // ========================================================================
    // Memory Array
    // ========================================================================
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // ========================================================================
    // Binary & Gray Pointers
    // ========================================================================
    reg  [PTR_WIDTH-1:0] wptr_bin, rptr_bin;
    wire [PTR_WIDTH-1:0] wptr_bin_next, rptr_bin_next;

    reg  [PTR_WIDTH-1:0] wptr_gray, rptr_gray;
    wire [PTR_WIDTH-1:0] wptr_gray_next, rptr_gray_next;

    // ========================================================================
    // CDC Synchronizers (2-FF chains)
    // ========================================================================
    reg [PTR_WIDTH-1:0] rptr_gray_w1, rptr_gray_w2;  // rptr synced to wclk
    reg [PTR_WIDTH-1:0] wptr_gray_r1, wptr_gray_r2;  // wptr synced to rclk

    // ========================================================================
    // Pointer Increment Logic
    // ========================================================================
    assign wptr_bin_next = wptr_bin + {{(PTR_WIDTH-1){1'b0}}, (w_en && !w_full)};
    assign rptr_bin_next = rptr_bin + {{(PTR_WIDTH-1){1'b0}}, (r_en && !r_empty)};

    // ========================================================================
    // Binary to Gray Conversion (CRITICAL for CDC safety)
    // ========================================================================
    // Gray code ensures only 1 bit changes per increment
    assign wptr_gray_next = (wptr_bin_next >> 1) ^ wptr_bin_next;
    assign rptr_gray_next = (rptr_bin_next >> 1) ^ rptr_bin_next;

    // ========================================================================
    // Write Pointer Registers (wclk domain)
    // ========================================================================
    always @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            wptr_bin  <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
            wptr_gray <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
        end else begin
            wptr_bin  <= wptr_bin_next;
            wptr_gray <= wptr_gray_next;
        end
    end

    // ========================================================================
    // Read Pointer Registers (rclk domain)
    // ========================================================================
    always @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            rptr_bin  <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
            rptr_gray <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
        end else begin
            rptr_bin  <= rptr_bin_next;
            rptr_gray <= rptr_gray_next;
        end
    end

    // ========================================================================
    // Synchronize Read Pointer into Write Clock Domain
    // ========================================================================
    always @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            rptr_gray_w1 <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
            rptr_gray_w2 <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
        end else begin
            rptr_gray_w1 <= rptr_gray;     // First FF
            rptr_gray_w2 <= rptr_gray_w1;  // Second FF (synchronized)
        end
    end

    // ========================================================================
    // Synchronize Write Pointer into Read Clock Domain
    // ========================================================================
    always @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            wptr_gray_r1 <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
            wptr_gray_r2 <= {PTR_WIDTH{1'b0}};  // FIXED: replaced '0
        end else begin
            wptr_gray_r1 <= wptr_gray;     // First FF
            wptr_gray_r2 <= wptr_gray_r1;  // Second FF (synchronized)
        end
    end

    // ========================================================================
    // FULL Detection (in wclk domain)
    // ========================================================================
    // FIFO is full when:
    // - MSB (extra bit) differs
    // - Second MSB differs
    // - All other bits are the same
    // This is done by inverting top 2 bits of synchronized read pointer
    assign w_full = (wptr_gray_next == 
                    {~rptr_gray_w2[PTR_WIDTH-1:PTR_WIDTH-2],
                      rptr_gray_w2[PTR_WIDTH-3:0]});

    // ========================================================================
    // EMPTY Detection (in rclk domain)
    // ========================================================================
    // FIFO is empty when Gray pointers match exactly
    assign r_empty = (rptr_gray_next == wptr_gray_r2);

    // ========================================================================
    // Memory Write (wclk domain)
    // ========================================================================
    always @(posedge wclk) begin
        if (w_en && !w_full)
            mem[wptr_bin[ADDR_WIDTH-1:0]] <= w_data;
    end

    // ========================================================================
    // Memory Read (rclk domain) - REGISTERED OUTPUT
    // ========================================================================
    always @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n)
            r_data <= {DATA_WIDTH{1'b0}};  // FIXED: replaced '0
        else if (r_en && !r_empty)
            r_data <= mem[rptr_bin[ADDR_WIDTH-1:0]];
    end

endmodule
