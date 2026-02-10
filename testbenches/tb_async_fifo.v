`timescale 1ns/1ps

// ============================================================================
// Async FIFO Testbench
// ============================================================================
// FIXED: Write process uses wclk, read process uses rclk
// Tests: Random writes/reads with different clock frequencies
// ============================================================================

module tb_async_fifo;

    localparam DATA_WIDTH = 16;
    localparam DEPTH      = 16;

    reg wclk, rclk;
    reg wrst_n, rrst_n;

    reg                   w_en;
    reg  [DATA_WIDTH-1:0] w_data;
    wire                  w_full;

    reg                   r_en;
    wire [DATA_WIDTH-1:0] r_data;
    wire                  r_empty;

    // DUT
    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .wclk(wclk),
        .wrst_n(wrst_n),
        .w_en(w_en),
        .w_data(w_data),
        .w_full(w_full),
        .rclk(rclk),
        .rrst_n(rrst_n),
        .r_en(r_en),
        .r_data(r_data),
        .r_empty(r_empty)
    );

    // ========================================================================
    // Clock Generation (Different frequencies)
    // ========================================================================
    // wclk = 50 MHz (period = 20ns)
    always #10 wclk = ~wclk;
    
    // rclk = ~29.4 MHz (period = 34ns) - intentionally different
    always #17 rclk = ~rclk;

    // ========================================================================
    // Reference Queue for Checking
    // ========================================================================
    reg [DATA_WIDTH-1:0] ref_q [0:1023];
    integer wr_ptr, rd_ptr;

    // Read tracking (1-cycle latency)
    reg pending_read;
    reg [DATA_WIDTH-1:0] expected_data;

    // ========================================================================
    // Initialization
    // ========================================================================
    initial begin
        $dumpfile("fifo.vcd");
        $dumpvars(0, tb_async_fifo);

        wclk = 0; 
        rclk = 0;
        w_en = 0; 
        r_en = 0;
        w_data = 0;
        wrst_n = 0; 
        rrst_n = 0;
        wr_ptr = 0; 
        rd_ptr = 0;
        pending_read = 0;

        // Reset sequence
        #50;
        wrst_n = 1;
        rrst_n = 1;
        #50;
    end

    // ========================================================================
    // WRITE Process (wclk domain) - FIXED
    // ========================================================================
    always @(posedge wclk) begin
        if (!wrst_n) begin
            w_en <= 0;
            w_data <= 0;
            wr_ptr <= 0;
        end else begin
            // Random write when not full
            if (!w_full && ($random % 2)) begin
                w_en <= 1;
                w_data <= $random;
                ref_q[wr_ptr] <= w_data;  // Store in reference queue
                wr_ptr <= wr_ptr + 1;
            end else begin
                w_en <= 0;
            end
        end
    end

    // ========================================================================
    // READ Process (rclk domain) - FIXED
    // ========================================================================
    always @(posedge rclk) begin
        if (!rrst_n) begin
            r_en <= 0;
            pending_read <= 0;
        end else begin
            // Check previous read result
            if (pending_read) begin
                if (r_data !== expected_data) begin
                    $display("ERROR at time %0t: exp=%h got=%h", 
                             $time, expected_data, r_data);
                    $fatal(1, "Data mismatch detected");
                end
                pending_read <= 0;
            end

            // Issue new read when FIFO not empty (random)
            if (!r_empty && ($random % 2) && !pending_read) begin
                r_en <= 1;
                expected_data <= ref_q[rd_ptr];
                rd_ptr <= rd_ptr + 1;
                pending_read <= 1;
            end else begin
                r_en <= 0;
            end
        end
    end

    // ========================================================================
    // Protocol Violation Checks
    // ========================================================================
    always @(posedge wclk) begin
        if (wrst_n && w_en && w_full) begin
            $display("ERROR: Write when FULL at time %0t", $time);
            $fatal(1, "Protocol violation");
        end
    end

    always @(posedge rclk) begin
        if (rrst_n && r_en && r_empty) begin
            $display("ERROR: Read when EMPTY at time %0t", $time);
            $fatal(1, "Protocol violation");
        end
    end

    // ========================================================================
    // Test Duration
    // ========================================================================
    initial begin
        #50000;
        $display("========================================");
        $display("PASS: Async FIFO verification complete");
        $display("Writes: %0d, Reads: %0d", wr_ptr, rd_ptr);
        $display("========================================");
        $finish;
    end

endmodule
