`timescale 1ns/1ps

module tb_pipelined_mac;

    reg         clk;
    reg         rst_n;
    reg         valid_in;
    reg [7:0]   a, b;

    wire        valid_out;
    wire [31:0] acc;

    // DUT
    pipelined_mac dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .stall(1'b0),
        .a(a),
        .b(b),
        .valid_out(valid_out),
        .acc(acc)
    );

    // Clock
    always #5 clk = ~clk;

    // Golden pipeline model (MATCHES RTL)
    reg        vld_d1, vld_d2;
    reg [7:0]  a_d1, b_d1;
    reg [15:0] mult_d2;
    reg [31:0] golden_acc;

    integer i;

    initial begin
        $dumpfile("mac.vcd");
        $dumpvars(0, tb_pipelined_mac);

        clk = 0;
        rst_n = 0;
        valid_in = 0;
        a = 0;
        b = 0;

        vld_d1 = 0;
        vld_d2 = 0;
        a_d1 = 0;
        b_d1 = 0;
        mult_d2 = 0;
        golden_acc = 0;

        #20;
        rst_n = 1;

        // Drive inputs
        for (i = 0; i < 50; i = i + 1) begin
            @(posedge clk);
            valid_in = 1;
            a = $random;
            b = $random;
        end

        @(posedge clk);
        valid_in = 0;

        // Drain pipeline
        repeat (5) @(posedge clk);

        // Final check
        if (acc !== golden_acc) begin
            $display("ERROR: MAC mismatch");
            $display("Expected = %h", golden_acc);
            $display("Got      = %h", acc);
            $fatal;
        end else begin
            $display("PASS: Pipelined MAC verified");
        end

        $finish;
    end

    // Golden pipeline (cycle-accurate)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_d1 <= 0;
            vld_d2 <= 0;
            a_d1   <= 0;
            b_d1   <= 0;
            mult_d2 <= 0;
            golden_acc <= 0;
        end else begin
            // Stage 1
            vld_d1 <= valid_in;
            if (valid_in) begin
                a_d1 <= a;
                b_d1 <= b;
            end

            // Stage 2
            vld_d2 <= vld_d1;
            if (vld_d1)
                mult_d2 <= a_d1 * b_d1;

            // Accumulate
            if (vld_d2)
                golden_acc <= golden_acc + mult_d2;
        end
    end

endmodule
