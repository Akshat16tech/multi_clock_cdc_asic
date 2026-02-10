// ============================================================================
// 2-Stage Pipelined MAC (Multiply-Accumulate)
// ============================================================================
// FIXED: All SystemVerilog constructs replaced with Verilog-2001
// Pipeline: Register inputs → Multiply → Accumulate
// ============================================================================

module pipelined_mac (
    input  wire        clk,
    input  wire        rst_n,

    // Input interface
    input  wire        valid_in,
    input  wire        stall,        // Backpressure from downstream FIFO
    input  wire [7:0]  a,
    input  wire [7:0]  b,

    // Output interface
    output reg         valid_out,
    output reg [31:0]  acc
);

    // ========================================================================
    // Pipeline Stage 1: Input Registers
    // ========================================================================
    reg        vld_s1;
    reg [7:0]  a_s1, b_s1;

    // ========================================================================
    // Pipeline Stage 2: Multiplier
    // ========================================================================
    reg        vld_s2;
    reg [15:0] mult_s2;

    // ========================================================================
    // Stage 1: Register Inputs (with stall awareness)
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_s1 <= 1'b0;
            a_s1   <= 8'd0;
            b_s1   <= 8'd0;
        end else begin
            // Only advance pipeline if not stalled
            vld_s1 <= valid_in && !stall;
            a_s1   <= a;
            b_s1   <= b;
        end
    end

    // ========================================================================
    // Stage 2: Multiply
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_s2  <= 1'b0;
            mult_s2 <= 16'd0;
        end else begin
            vld_s2  <= vld_s1;
            mult_s2 <= a_s1 * b_s1;
        end
    end

    // ========================================================================
    // Stage 3: Accumulator
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc       <= 32'd0;
            valid_out <= 1'b0;
        end else begin
            valid_out <= vld_s2;
            if (vld_s2)
                acc <= acc + {16'd0, mult_s2};  // Zero-extend multiply result
        end
    end

endmodule
