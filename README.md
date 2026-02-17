# Z1-SoC: High-Performance RISC-V SoC with AI Acceleration

## Overview

Z1-SoC is a commercial-grade System-on-Chip design featuring:

- **CPU**: 8-core RISC-V RV64GC processor (3.0 GHz target)
- **NPU**: 96 TOPS INT8 Neural Processing Unit
- **DNPU**: 192 TOPS INT8 Deep Neural Processing Unit
- **Memory**: 128 GB DDR5-6400 (8 channels, 409.6 GB/s bandwidth)
- **Interconnect**: 4x4 Mesh Network-on-Chip with AXI5/ACE support

## Directory Structure

```
soc_rtl/
├── docs/                    # Documentation
│   └── SOC_ARCHITECTURE_SPEC.md
├── rtl/                     # RTL source code
│   ├── common/              # Common definitions and libraries
│   │   ├── soc_defines.vh   # Global defines
│   │   ├── soc_pkg.sv       # SystemVerilog packages
│   │   └── generic_lib/     # Reusable components
│   ├── cpu/                 # RISC-V CPU subsystem
│   │   ├── riscv_core/      # Core pipeline
│   │   ├── cache/           # Cache hierarchy
│   │   ├── mmu/             # Memory management
│   │   └── fpu/             # Floating-point unit
│   ├── npu/                 # Neural Processing Unit
│   │   ├── tensor_engine/   # Systolic array cores
│   │   └── npu_dma.sv       # DMA engine
│   ├── dnpu/                # Deep Neural Processing Unit
│   │   ├── dle_engine/      # Deep learning engines
│   │   └── transformer_accel.sv
│   ├── memory/              # Memory subsystem
│   │   └── ddr5_ctrl/       # DDR5 controller
│   ├── interconnect/        # Network-on-Chip
│   ├── peripherals/         # I/O peripherals
│   └── soc_top.sv           # Top-level integration
├── verification/            # Testbench and verification
│   ├── tb/
│   └── tests/
├── scripts/                 # Build scripts
├── soc_filelist.f           # File list for synthesis
└── README.md
```

## Key Features

### RISC-V CPU Core (RV64GC)
- 7-stage superscalar out-of-order pipeline
- 6-issue, 8-retire width
- 256-entry ROB, 384 physical registers
- Branch prediction (BTB + BHT + RAS)
- Full RV64IMAFDC support with vector extensions

### NPU (96 TOPS INT8)
- 4x Tensor Cores (24 TOPS each)
- 128x128 systolic array per core
- 16MB on-chip SRAM
- INT8/INT16/FP16/BF16 support

### DNPU (192 TOPS INT8)
- 8x Deep Learning Engines
- Transformer acceleration (64 attention heads)
- 2:4 structured sparsity support
- 8MB KV-Cache for LLM inference

### Memory Subsystem
- DDR5-6400, 8 channels
- 128 GB capacity
- 409.6 GB/s peak bandwidth
- ECC support

## Building and Simulation

### Prerequisites
- SystemVerilog-compatible simulator (VCS, Questa, Xcelium)
- Synthesis tool (Design Compiler, Genus)

### Simulation
```bash
# Using VCS
vcs -f soc_filelist.f -top soc_tb_top -full64 -debug_access+all

# Using Questa
vlog -f soc_filelist.f
vsim -c soc_tb_top
```

### Synthesis
```bash
# Using Design Compiler
dc_shell -f scripts/synthesize.tcl
```

## Performance Targets

| Component | Target | Unit |
|-----------|--------|------|
| CPU Frequency | 3.0 | GHz |
| NPU Performance | 96 | TOPS INT8 |
| DNPU Performance | 192 | TOPS INT8 |
| Memory Bandwidth | 409.6 | GB/s |
| Power (TDP) | 150-250 | W |

## License

Proprietary - All rights reserved.

## Version History

- v1.0 - Initial release
