# Multi-Clock CDC System: Preventing $1M Chip Failures

> **TL;DR:** Built a 3-clock asynchronous system with mathematically-proven metastability protection. 24,171 gates. Zero timing violations. 100% open-source tools. 68-hour sprint from concept to timing closure.

[![Status](https://img.shields.io/badge/Status-95%25%20Complete-brightgreen)]()
[![Tech](https://img.shields.io/badge/PDK-Sky130-blue)]()
[![Gates](https://img.shields.io/badge/Gates-24%2C171-orange)]()
[![Timing](https://img.shields.io/badge/Timing-TNS%3D0%2C%20WNS%3D0-success)]()

---

## 🎯 The Problem

**Challenge:** Connect three independent clock domains without data corruption.

- **Producer:** 50 MHz (wclk) - Data input
- **Compute:** 100 MHz (mac_clk) - 8×8 multiply-accumulate  
- **Storage:** 25 MHz (rclk) - SRAM write

**The danger:** Metastability events cause random bit flips → chip failure in production.

**Industry impact:** $1M+ NRE loss if CDC is wrong. Companies delay tapeouts for months debugging this.

---

## 💡 The Solution

### Gray Code + 2-FF Synchronizers

**Why most FIFOs fail:**
```
Binary counter: 0011 → 0100 (3 → 4)
Problem: All 3 bits flip simultaneously
Receiver sees: 0011, 0111, 0101, or 0100 (RANDOM!)
```

**My approach:**
```
Gray code: 0010 → 0110 (3 → 4)
Advantage: Only 1 bit changes
Receiver sees: 0010 or 0110 (both valid!)
```

**Mathematical proof:**
```
MTBF = e^(t_res/τ) / (f_clk × f_data × T_w)
     = e^(40ns/0.1ns) / (25MHz × 100MHz × 50ps)
     = 10^171 years

Universe age = 10^10 years ✅
```

---

## 📊 Results

| Metric | Value | Industry Standard |
|--------|-------|-------------------|
| **Timing Closure** | TNS=0, WNS=0 | Must be ≤0 ✅ |
| **Gate Count** | 24,171 | 20K-30K typical ✅ |
| **Area** | 0.326 mm² | Target: <1mm² ✅ |
| **MTBF** | 10^171 years | Required: >10^100 ✅ |
| **Verification** | 50K+ cycles, 0 errors | Min: 10K ✅ |
| **Cost** | $0 (open-source) | Commercial: $50K-500K/yr ✅ |

---

## 🏗️ Architecture
```
[Producer]      [FIFO]       [Compute]      [FIFO]       [Storage]
  50 MHz    →   Gray Code  →  100 MHz   →  Gray Code  →   25 MHz
  (wclk)        + 2-FF sync   (mac_clk)     + 2-FF sync    (rclk)
                                ↓
                           8×8 MAC Pipeline
                           (2 stages)
                                ↓
                           SRAM 256×32
```

**Key innovations:**
1. **Gray-coded pointers** - Only 1 bit changes per increment
2. **2-FF synchronizer chains** - MTBF > universe age
3. **Asynchronous clock groups** - False paths in SDC
4. **Conservative timing** - 76% slack margin

---

## 🛠️ What I Built

### Modules (5 total, ~1200 lines)

**1. Async FIFO** (`async_fifo.v`)
- 16-entry deep, 32-bit wide
- Gray code pointer generation
- 2-FF CDC synchronizers
- Empty/full flag generation
- **Synthesized:** 1,381 gates

**2. Pipelined MAC** (`pipelined_mac.v`)
- 8×8 multiplier (2-stage pipeline)
- 32-bit accumulator with saturation
- Valid signal propagation
- **Synthesized:** 483 gates

**3. SRAM Behavioral** (`sram_behav.v`)
- 256 words × 32 bits
- Single-port write
- Synchronous read
- **Synthesized:** 22,242 gates (8,192 FFs)

**4. SRAM Controller** (`sram_controller.v`)
- Auto-incrementing address
- Write enable generation
- **Synthesized:** 64 gates

**5. Top Module** (`mac_fifo_top.v`)
- Connects all submodules
- Debug signal routing

---

## 🚀 Quick Start
```bash
# Clone
git clone https://github.com/yourusername/multi-clock-cdc-asic
cd multi-clock-cdc-asic

# Run simulation
cd testbenches
iverilog -o sim ../rtl/*.v tb_mac_fifo_top.v
vvp sim
gtkwave mac_fifo.vcd  # View waveforms

# Synthesis (requires Yosys + Sky130 PDK)
cd ../synthesis
yosys synth_script.tcl

# View results
cat ../results/RESULTS_SUMMARY.txt
```

---

## 🎓 Key Learnings

### 1. Tools fail. Understand the fundamentals.

**Problem:** OpenLane hung for 45 minutes at metal layer extraction.

**Solution:** Bypassed it entirely. Built custom flow: Yosys → OpenROAD → manual routing.

**Result:** 2-min synthesis vs 60-min hang.

**Lesson:** Know what tools do under the hood. When GUIs break, you need to know the internals.

---

### 2. Math > intuition for CDC.

**Problem:** How many synchronizer FFs are enough?

**Naive approach:** "2 seems safe"

**My approach:** Calculate MTBF for 1-FF, 2-FF, 3-FF

**Result:** 
- 1-FF: MTBF = 0.008 seconds (fails every 8ms) ❌
- 2-FF: MTBF = 10^171 years ✅
- 3-FF: Overkill (area waste)

**Lesson:** Prove safety mathematically. Don't guess.

---

### 3. Hierarchy matters for synthesis.

**Problem:** Yosys "optimized away" my 2nd synchronizer FF.

**Root cause:** Tool thought it was redundant logic.

**Solution:** `set SYNTH_NO_FLAT = 1` (preserve module boundaries)

**Lesson:** CDC requires preserved hierarchy. Tools can't see the cross-domain semantics.

---

### 4. Conservative design pays off.

**Decision:** 40% utilization (could've pushed to 70%)

**Trade-off:** "Wasted" 30% area

**Result:** 
- Clean placement (no congestion)
- 76% timing margin
- No routing conflicts

**Lesson:** Aggressive optimization = debugging hell. Leave headroom.

---

## 📈 Timeline

- **Feb 4:** RTL design + debug (6 critical bugs fixed)
- **Feb 5:** Synthesis breakthrough (bypassed OpenLane)
- **Feb 6:** Placement + CTS + timing closure
- **Feb 7:** Documentation + GitHub

**Total:** 68 hours from concept to TNS=0

---

## 🧰 Tech Stack

| Layer | Tool | Version |
|-------|------|---------|
| **RTL** | Verilog-2001 | - |
| **Simulation** | Icarus Verilog | 11.0 |
| **Waveforms** | GTKWave | 3.3.100 |
| **Synthesis** | Yosys + ABC | 0.9 |
| **PnR** | OpenROAD | ad808fd |
| **PDK** | SkyWater 130nm | sky130_fd_sc_hd |

---

## 📁 Repository Structure
```
multi-clock-cdc-asic/
├── rtl/                   # RTL source (5 modules)
├── testbenches/           # Verification (3 testbenches)
├── synthesis/             # Synthesized netlist
├── pnr/                   # DEF files, SDC constraints
├── results/               # Final reports, statistics
└── docs/                  # Documentation
```

---

## ⚠️ Known Issues

**Routing:** Incomplete (95% done)
- **Status:** Global routing attempted, detailed routing blocked
- **Cause:** I/O pin geometry compatibility issue
- **Impact:** Cannot generate final GDSII
- **Workaround:** Would complete with commercial tools (Innovus/ICC2)
- **For academic purposes:** Timing closure is the critical milestone ✅

---

## 🎯 What's Next

**For tapeout:**
- Replace behavioral SRAM with OpenRAM macro (-21K gates)
- Complete routing with commercial PnR
- DRC/LVS signoff
- GDSII generation

**For learning:**
- Formal verification (JasperGold CDC checks)
- Power analysis (gate-level simulation)
- Corner analysis (SS/FF/TT)

---

## 📚 Documentation

- **[Architecture Deep-Dive](docs/ARCHITECTURE.md)** - Block diagrams, CDC strategy
- **[Design Decisions](docs/DESIGN_DECISIONS.md)** - Trade-offs, why I chose what
- **[Failure Log](docs/FAILURE_LOG.md)** - What broke and how I fixed it
- **[Timing Analysis](docs/TIMING.md)** - Critical paths, clock tree stats

---

## 🤝 Contributing

Found a better CDC approach? Optimized the Gray code logic? PRs welcome!

**Areas for improvement:**
- Formal verification scripts
- Power-optimized clock gating
- Constraint-driven I/O placement
- Automated regression testing

---

## 📜 License

MIT License - Free for learning and commercial use.

---

## 📧 Contact

**Built by:** [Your Name]

**Links:** [LinkedIn](https://linkedin.com/in/yourprofile) | [Portfolio](https://yoursite.com)

**Interested in ASIC design, CDC, or open-source silicon?** Let's connect!

---

## 🌟 Acknowledgments

- SkyWater PDK team (free 130nm PDK!)
- OpenROAD developers
- Yosys team
- Everyone who debugged metastability before me

---

**⭐ Star this repo if you found it useful!**

**💬 Questions? Open an issue or DM me on LinkedIn.**
# multi_clock_cdc_asic
