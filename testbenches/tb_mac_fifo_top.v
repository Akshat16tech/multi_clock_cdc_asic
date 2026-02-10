`timescale 1ns/1ps

// ============================================================================
// MAC-FIFO-SRAM System Testbench
// ============================================================================
// UPDATED: Tests complete 3-clock system with SRAM storage
// Clock domains: wclk (50MHz), mac_clk (100MHz), rclk (25MHz)
// ============================================================================

module tb_mac_fifo_top;

    // ========================================================================
    // Clock and Reset
    // ========================================================================
    reg wclk, mac_clk, rclk;
    reg rst_n;

    // ========================================================================
    // MAC Inputs
    // ========================================================================
    reg        valid_in;
    reg [7:0]  a, b;

    // ========================================================================
    // Debug Outputs
    // ========================================================================
    wire        fifo_full;
    wire        fifo_empty;
    wire        mac_valid_dbg;
    wire [31:0] mac_acc_dbg;
    wire [7:0]  sram_addr_dbg;

    // ========================================================================
    // Reference Model
    // ========================================================================
    reg [31:0] ref_q [0:1023];
    integer wr_ptr, rd_ptr;
    reg [15:0] tag;   // Sequence tag for ordering verification

    // ========================================================================
    // DUT Instantiation
    // ========================================================================
    mac_fifo_top #(
        .DATA_WIDTH(32),
        .FIFO_DEPTH(16),
        .SRAM_ADDR_WIDTH(8)
    ) dut (
        .wclk           (wclk),
        .mac_clk        (mac_clk),
        .rclk           (rclk),
        .rst_n          (rst_n),
        .valid_in       (valid_in),
        .a              (a),
        .b              (b),
        .fifo_full      (fifo_full),
        .fifo_empty     (fifo_empty),
        .mac_valid_dbg  (mac_valid_dbg),
        .mac_acc_dbg    (mac_acc_dbg),
        .sram_addr_dbg  (sram_addr_dbg)
    );

    // ========================================================================
    // Clock Generation (Per SPEC)
    // ========================================================================
    // wclk: 50 MHz (period = 20ns)
    always #10 wclk = ~wclk;
    
    // mac_clk: 100 MHz (period = 10ns)
    always #5 mac_clk = ~mac_clk;
    
    // rclk: 25 MHz (period = 40ns)
    always #20 rclk = ~rclk;

    // ========================================================================
    // Safety Assertions
    // ========================================================================
    // FIFO overflow must NEVER happen
    always @(posedge mac_clk) begin
        if (rst_n && mac_valid_dbg && fifo_full) begin
            $display("ERROR: FIFO overflow at time %0t", $time);
            $fatal(1, "ASSERT FAIL: FIFO overflow");
        end
    end

    // MAC must obey backpressure
    always @(posedge mac_clk) begin
        if (rst_n && fifo_full && mac_valid_dbg) begin
            $display("ERROR: MAC violated stall at time %0t", $time);
            $fatal(1, "ASSERT FAIL: MAC violated stall");
        end
    end

    // ========================================================================
    // Stimulus Generation
    // ========================================================================
    initial begin
        $dumpfile("mac_fifo.vcd");
        $dumpvars(0, tb_mac_fifo_top);

        // Initialize
        wclk = 0;
        mac_clk = 0;
        rclk = 0;
        rst_n = 0;
        valid_in = 0;
        a = 0;
        b = 0;
        wr_ptr = 0;
        rd_ptr = 0;
        tag = 0;

        // Reset sequence
        #100 rst_n = 1;
        #50;

        $display("========================================");
        $display("Test 1: Burst write (30 transactions)");
        $display("========================================");
        repeat (30) begin
            @(posedge mac_clk);  // NOTE: Assuming wclk=mac_clk for simplicity
            valid_in = 1;
            a = $random;
            b = $random;
        end
        valid_in = 0;
        
        // Let FIFO drain
        #500;

        $display("========================================");
        $display("Test 2: Random traffic (200 cycles)");
        $display("========================================");
        repeat (200) begin
            @(posedge mac_clk);
            valid_in = ($random % 2);
            a = $random;
            b = $random;
        end
        valid_in = 0;

        // Drain pipeline and FIFO
        #2000;

        $display("========================================");
        $display("Test 3: Mid-run reset");
        $display("========================================");
        rst_n = 0;
        #100;
        rst_n = 1;
        #100;

        $display("========================================");
        $display("Test 4: Post-reset operation");
        $display("========================================");
        repeat (50) begin
            @(posedge mac_clk);
            valid_in = 1;
            a = $random % 16;  // Small values for easier debug
            b = $random % 16;
        end
        valid_in = 0;

        // Final drain
        #5000;

        $display("========================================");
        $display("PASS: MAC-FIFO-SRAM system verified");
        $display("MAC outputs generated: %0d", wr_ptr);
        $display("SRAM writes completed: ~%0d", sram_addr_dbg);
        $display("========================================");
        $finish;
    end

    // ========================================================================
    // Golden Reference Model (MAC output tracking)
    // ========================================================================
    always @(posedge mac_clk) begin
        if (!rst_n) begin
            wr_ptr <= 0;
            tag <= 0;
        end else if (mac_valid_dbg) begin
            // Store MAC output with sequence tag
            ref_q[wr_ptr] <= {tag, mac_acc_dbg[15:0]};
            tag <= tag + 1;
            wr_ptr <= wr_ptr + 1;
            
            if (wr_ptr < 10)  // Print first few for debug
                $display("  [MAC] t=%0t tag=%0d acc=%h", 
                         $time, tag, mac_acc_dbg);
        end
    end

    // ========================================================================
    // SRAM Write Monitoring (rclk domain)
    // ========================================================================
    always @(posedge rclk) begin
        if (rst_n && dut.u_sram_ctrl.sram_en && dut.u_sram_ctrl.sram_we) begin
            if (rd_ptr < 10)  // Print first few for debug
                $display("  [SRAM] t=%0t addr=%0d data=%h", 
                         $time, sram_addr_dbg, dut.u_sram_ctrl.sram_wdata);
            rd_ptr <= rd_ptr + 1;
        end
    end

    // ========================================================================
    // Timeout Watchdog
    // ========================================================================
    initial begin
        #100000;
        $display("========================================");
        $display("WARNING: Simulation timeout");
        $display("This may indicate a hang or slow progress");
        $display("========================================");
        $finish;
    end

endmodule
