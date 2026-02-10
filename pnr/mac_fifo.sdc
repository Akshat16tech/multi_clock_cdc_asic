# ============================================================================
# Timing Constraints for Multi-Clock MAC-FIFO-SRAM System
# ============================================================================
# CORRECTED: All 3 clocks with proper periods per spec
# ============================================================================

# ============================================================================
# Clock Definitions (per SPEC.md)
# ============================================================================
# wclk:    50 MHz  → period = 20.0 ns
# mac_clk: 100 MHz → period = 10.0 ns
# rclk:    25 MHz  → period = 40.0 ns
# ============================================================================

create_clock -name wclk    -period 20.0 [get_ports wclk]
create_clock -name mac_clk -period 10.0 [get_ports mac_clk]
create_clock -name rclk    -period 40.0 [get_ports rclk]

# ============================================================================
# Clock Groups (Asynchronous)
# ============================================================================
# All three clocks are completely asynchronous with no phase relationship
set_clock_groups -asynchronous \
    -group {wclk} \
    -group {mac_clk} \
    -group {rclk}

# ============================================================================
# Input Delays
# ============================================================================
# Assume external logic provides data with 30% of clock period as setup time
set_input_delay -clock wclk -max [expr 20.0 * 0.3] [get_ports {a b valid_in}]
set_input_delay -clock wclk -min 0.0                [get_ports {a b valid_in}]

# ============================================================================
# Output Delays
# ============================================================================
# Debug outputs don't need strict timing, but constrain for completeness
set_output_delay -clock mac_clk -max 3.0 [get_ports mac_valid_dbg]
set_output_delay -clock mac_clk -min 0.0 [get_ports mac_valid_dbg]
set_output_delay -clock mac_clk -max 3.0 [get_ports mac_acc_dbg]
set_output_delay -clock mac_clk -min 0.0 [get_ports mac_acc_dbg]

set_output_delay -clock rclk -max 8.0 [get_ports sram_addr_dbg]
set_output_delay -clock rclk -min 0.0 [get_ports sram_addr_dbg]

set_output_delay -clock mac_clk -max 3.0 [get_ports fifo_full]
set_output_delay -clock mac_clk -min 0.0 [get_ports fifo_full]
set_output_delay -clock rclk -max 8.0    [get_ports fifo_empty]
set_output_delay -clock rclk -min 0.0    [get_ports fifo_empty]

# ============================================================================
# False Paths for CDC Synchronizers
# ============================================================================
# Gray code pointer synchronizers in async FIFO (2-FF chains)
# These paths are intentionally metastable and must not be timing analyzed

# Write pointer synchronization (mac_clk → rclk)
set_false_path -from [get_pins {u_fifo/wptr_gray_reg[*]/Q}] \
               -to   [get_pins {u_fifo/wptr_gray_r1_reg[*]/D}]

# Read pointer synchronization (rclk → mac_clk)
set_false_path -from [get_pins {u_fifo/rptr_gray_reg[*]/Q}] \
               -to   [get_pins {u_fifo/rptr_gray_w1_reg[*]/D}]

# ============================================================================
# Max Delay for Synchronizer Chains
# ============================================================================
# Ensure second FF in sync chain meets timing
# Allow 1.5x destination clock period for metastability resolution
set_max_delay 15.0 -from [get_pins {u_fifo/wptr_gray_r1_reg[*]/Q}] \
                   -to   [get_pins {u_fifo/wptr_gray_r2_reg[*]/D}]

set_max_delay 15.0 -from [get_pins {u_fifo/rptr_gray_w1_reg[*]/Q}] \
                   -to   [get_pins {u_fifo/rptr_gray_w2_reg[*]/D}]
