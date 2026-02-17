# Z1-SoC: High-Performance RISC-V SoC with AI Acceleration
## Architecture Specification Document v1.0

---

## 1. Executive Summary

The Z1-SoC is a commercial-grade System-on-Chip designed for desktop and edge AI applications, featuring a 64-bit RISC-V multi-core processor, dual neural processing units (NPU and DNPU), and a high-bandwidth memory subsystem. This document provides the complete architectural specification for RTL implementation.

### Target Specifications Summary

| Component | Specification |
|-----------|--------------|
| CPU | 8-core RV64GC RISC-V, 3.0 GHz target |
| NPU | 96 TOPS INT8 (48 TOPS INT16/FP16) |
| DNPU | 192 TOPS INT8 (96 TOPS INT16/FP16) |
| Memory | 128 GB DDR5-6400 (8 channels) |
| Process | Target: 5nm/7nm FinFET |
| TDP | 150-250W configurable |

---

## 2. System Architecture Overview

### 2.1 Top-Level Block Diagram

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              Z1-SoC Top Level                                   │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                         CPU COMPLEX (CCX)                                │   │
│  │  ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐│   │
│  │  │Core 0│ │Core 1│ │Core 2│ │Core 3│ │Core 4│ │Core 5│ │Core 6│ │Core 7││   │
│  │  │RV64GC│ │RV64GC│ │RV64GC│ │RV64GC│ │RV64GC│ │RV64GC│ │RV64GC│ │RV64GC││   │
│  │  └──┬───┘ └──┬───┘ └──┬───┘ └──┬───┘ └──┬───┘ └──┬───┘ └──┬───┘ └──┬───┘│   │
│  │     └────────┴────────┴────────┴────────┴────────┴────────┴────────┘    │   │
│  │                              │ L3 Cache (32MB)                          │   │
│  └──────────────────────────────┼──────────────────────────────────────────┘   │
│                                 │                                               │
│  ┌──────────────────────────────┼──────────────────────────────────────────┐   │
│  │                    COHERENT INTERCONNECT (NoC)                           │   │
│  │         AXI5/ACE Coherent Mesh Network with QoS                          │   │
│  └───────┬──────────────────────┼───────────────────────┬──────────────────┘   │
│          │                      │                       │                       │
│  ┌───────┴───────┐      ┌───────┴───────┐       ┌──────┴───────┐               │
│  │  NPU COMPLEX  │      │  DNPU COMPLEX │       │MEMORY SUBSYSTEM│              │
│  │   96 TOPS     │      │   192 TOPS    │       │  DDR5-6400    │               │
│  │  ┌─────────┐  │      │  ┌─────────┐   │       │  8-Channel    │               │
│  │  │Tensor   │  │      │  │Deep     │   │       │  128GB Total  │               │
│  │  │Engine x4│  │      │  │Learning │   │       │  409.6 GB/s   │               │
│  │  └─────────┘  │      │  │Engine x8│   │       └───────────────┘               │
│  │  Local SRAM   │      │  └─────────┘   │                                       │
│  │  16MB         │      │  Local SRAM    │                                       │
│  └───────────────┘      │  32MB          │                                       │
│                         └─────────────────┘                                       │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                        PERIPHERAL SUBSYSTEM                              │   │
│  │  ┌────────┐ ┌────────┐ ┌────────┐ ┌────────┐ ┌────────┐ ┌────────┐      │   │
│  │  │PCIe 5.0│ │USB4 x4 │ │Display │ │Ethernet│ │Security│ │GPIO/I2C│      │   │
│  │  │x16     │ │        │ │HDMI/DP │ │10GbE   │ │Module  │ │SPI/UART│      │   │
│  │  └────────┘ └────────┘ └────────┘ └────────┘ └────────┘ └────────┘      │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                      POWER MANAGEMENT UNIT (PMU)                         │   │
│  │            Clock Gating, Voltage Scaling, Thermal Management             │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Power Domains

| Domain | Components | Voltage | Clock |
|--------|-----------|---------|-------|
| PD_CPU | CPU Cores + L3 Cache | 0.8V-1.2V DVFS | 1.0-3.0 GHz |
| PD_NPU | NPU Complex | 0.75V-1.0V DVFS | 500-1500 MHz |
| PD_DNPU | DNPU Complex | 0.75V-1.0V DVFS | 500-1500 MHz |
| PD_MEM | Memory Controller | 1.1V Fixed | 6400 MT/s |
| PD_PERI | Peripherals | 1.8V/3.3V | Various |
| PD_ALWAYS | Boot ROM, PMU | 1.0V Fixed | 32 KHz - 100 MHz |

---

## 3. RISC-V CPU Subsystem

### 3.1 Core Architecture (RV64GC)

Each CPU core implements the full RV64GC (RV64IMAFDC) instruction set:

**Extensions:**
- **I**: Integer operations (64-bit)
- **M**: Multiply/divide
- **A**: Atomic operations
- **F**: Single-precision floating-point
- **D**: Double-precision floating-point
- **C**: Compressed instructions (16-bit)
- **V**: Vector extensions (RVV 1.0)
- **Zba/Zbb/Zbc/Zbs**: Bit manipulation
- **Zfh**: Half-precision floating-point
- **Zicbom/Zicbop**: Cache management
- **Sv48**: Virtual memory (48-bit VA)

### 3.2 Pipeline Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    7-Stage Superscalar Out-of-Order Pipeline                │
├─────────────────────────────────────────────────────────────────────────────┤
│ Stage 1   │ Stage 2   │ Stage 3   │ Stage 4   │ Stage 5   │ Stage 6   │Stg7 │
│ IF1       │ IF2       │ ID        │ REN       │ SCH       │ EX        │ WB  │
├───────────┼───────────┼───────────┼───────────┼───────────┼───────────┼─────┤
│ I$ Tag    │ I$ Data   │ Decode    │ Register  │ Issue     │ ALU 0     │Write│
│ Branch    │ ITLB      │ Classify  │ Rename    │ Queue     │ ALU 1     │Back │
│ Predict   │ Align     │ Register  │ Alloc     │ Select    │ ALU 2     │     │
│ Fetch     │ Queue     │ Read      │ ROB       │ Dispatch  │ MUL/DIV   │     │
│           │           │           │           │           │ FPU       │     │
│           │           │           │           │           │ AGU       │     │
│           │           │           │           │           │ Branch    │     │
└───────────┴───────────┴───────────┴───────────┴───────────┴───────────┴─────┘

Execution Units per Core:
- 4x ALU (arithmetic, logic, shifts)
- 2x MUL/DIV units (integer multiply/divide)
- 2x FPU (floating-point add, mul, fma)
- 2x AGU (address generation units)
- 1x Branch unit
- 1x Vector unit (4-lane)
```

### 3.3 Microarchitecture Parameters

| Parameter | Value |
|-----------|-------|
| Issue Width | 6 instructions/cycle |
| Retire Width | 8 instructions/cycle |
| ROB Entries | 256 |
| Physical Registers | 384 INT, 256 FP |
| Load Queue | 64 entries |
| Store Queue | 48 entries |
| Branch Target Buffer | 8K entries, 2-way |
| Return Address Stack | 32 entries |
| L1 I-Cache | 64 KB, 4-way, 64B line |
| L1 D-Cache | 64 KB, 8-way, 64B line |
| L2 Cache (per 2 cores) | 2 MB, 16-way |
| L3 Cache (shared) | 32 MB, 32-way |

### 3.4 Cache Coherency Protocol

Modified MESI protocol with support for:
- **M**: Modified - dirty cache line
- **E**: Exclusive - clean, sole owner
- **S**: Shared - clean, multiple owners
- **I**: Invalid - not present
- **O**: Owner - dirty, shared (extension)

---

## 4. NPU Subsystem (96 TOPS INT8)

### 4.1 Architecture Overview

The NPU is optimized for convolutional neural networks and general matrix operations:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           NPU COMPLEX (96 TOPS)                             │
├─────────────────────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │                    NPU Control Processor                             │    │
│  │         RISC-V RV32IMA Controller + DMA Engine + Command Queue       │    │
│  └──────────────────────────────┬──────────────────────────────────────┘    │
│                                 │                                           │
│  ┌──────────────────────────────┼──────────────────────────────────────┐    │
│  │                      TENSOR ENGINE ARRAY                             │    │
│  │  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐                 │    │
│  │  │ Tensor  │  │ Tensor  │  │ Tensor  │  │ Tensor  │  4x Tensor      │    │
│  │  │ Core 0  │  │ Core 1  │  │ Core 2  │  │ Core 3  │  Engines        │    │
│  │  │ 24 TOPS │  │ 24 TOPS │  │ 24 TOPS │  │ 24 TOPS │                 │    │
│  │  └────┬────┘  └────┬────┘  └────┬────┘  └────┬────┘                 │    │
│  │       │            │            │            │                       │    │
│  │  ┌────┴────────────┴────────────┴────────────┴────┐                 │    │
│  │  │         Local SRAM (16 MB Total)               │                 │    │
│  │  │         4MB per Tensor Engine                  │                 │    │
│  │  └────────────────────────────────────────────────┘                 │    │
│  └─────────────────────────────────────────────────────────────────────┘    │
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │                    SHARED RESOURCES                                  │    │
│  │  Weight Cache (2MB) │ Activation Buffer (4MB) │ Accumulator (512KB) │    │
│  └─────────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 4.2 Tensor Core Architecture

Each Tensor Core contains:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                     TENSOR CORE (24 TOPS @ 1GHz)                            │
├─────────────────────────────────────────────────────────────────────────────┤
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                    MATRIX MULTIPLY UNIT (MMU)                         │  │
│  │  ┌─────────────────────────────────────────────────────────────────┐  │  │
│  │  │  128 x 128 INT8 MAC Array (systolic)                           │  │  │
│  │  │  16,384 MACs @ 1GHz = 24 TOPS INT8                             │  │  │
│  │  │  12 TOPS INT16 / 12 TOPS FP16                                  │  │  │
│  │  └─────────────────────────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│  │Input Buffer │  │Weight Buffer│  │ Accumulator │  │Output Buffer│        │
│  │   256 KB    │  │   256 KB    │  │   512 KB    │  │   256 KB    │        │
│  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘        │
│                                                                             │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  Activation Units: ReLU, Sigmoid, Tanh, GELU, Swish                   │  │
│  │  Pooling Units: MaxPool, AvgPool (2x2 to 7x7)                         │  │
│  │  Normalization: BatchNorm, LayerNorm                                  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 4.3 NPU Performance Targets

| Metric | Value |
|--------|-------|
| INT8 Throughput | 96 TOPS @ 1GHz |
| INT16 Throughput | 48 TOPS |
| FP16 Throughput | 48 TFLOPS |
| BF16 Throughput | 48 TFLOPS |
| On-chip Memory | 16 MB |
| External Bandwidth | 128 GB/s (via NoC) |
| Power Efficiency | 5 TOPS/W (target) |

---

## 5. DNPU Subsystem (192 TOPS INT8)

### 5.1 Architecture Overview

The DNPU is optimized for transformer models and large language models:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          DNPU COMPLEX (192 TOPS)                            │
├─────────────────────────────────────────────────────────────────────────────┤
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                  DNPU Control Processor                                │  │
│  │       RISC-V RV64GC Controller + Multi-level Command Scheduler         │  │
│  └──────────────────────────────┬────────────────────────────────────────┘  │
│                                 │                                           │
│  ┌──────────────────────────────┼────────────────────────────────────────┐  │
│  │                   DEEP LEARNING ENGINE ARRAY                          │  │
│  │                                                                        │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐                 │  │
│  │  │  DLE 0   │ │  DLE 1   │ │  DLE 2   │ │  DLE 3   │                 │  │
│  │  │ 24 TOPS  │ │ 24 TOPS  │ │ 24 TOPS  │ │ 24 TOPS  │ Row 0           │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘                 │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐                 │  │
│  │  │  DLE 4   │ │  DLE 5   │ │  DLE 6   │ │  DLE 7   │                 │  │
│  │  │ 24 TOPS  │ │ 24 TOPS  │ │ 24 TOPS  │ │ 24 TOPS  │ Row 1           │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘                 │  │
│  │                          8x Deep Learning Engines                      │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                TRANSFORMER ACCELERATION UNIT                           │  │
│  │  Multi-Head Attention: 64 heads parallel                              │  │
│  │  Position Encoding: Rotary/Absolute                                    │  │
│  │  Softmax: Hardware tree-reduction                                      │  │
│  │  Layer Normalization: FP32 accumulator                                 │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                      LOCAL SRAM (32 MB)                               │  │
│  │  4MB per DLE + Shared KV-Cache (8MB)                                  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                 SPARSE COMPUTING ENGINE                                │  │
│  │  2:4 Structured Sparsity Support                                       │  │
│  │  Weight Compression: Up to 4x effective density                        │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 5.2 Deep Learning Engine (DLE) Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                  DEEP LEARNING ENGINE (24 TOPS @ 1GHz)                      │
├─────────────────────────────────────────────────────────────────────────────┤
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                 MATRIX PROCESSING UNIT (MPU)                          │  │
│  │  ┌─────────────────────────────────────────────────────────────────┐  │  │
│  │  │  128 x 128 Systolic Array with Sparsity Support                 │  │  │
│  │  │  INT8: 24 TOPS | INT16: 12 TOPS | FP16: 12 TFLOPS              │  │  │
│  │  └─────────────────────────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │                    ATTENTION PROCESSING UNIT                          │   │
│  │  ┌───────────────┐  ┌───────────────┐  ┌───────────────┐             │   │
│  │  │ Q Projection  │  │ K Projection  │  │ V Projection  │             │   │
│  │  │   8 lanes     │  │   8 lanes     │  │   8 lanes     │             │   │
│  │  └───────────────┘  └───────────────┘  └───────────────┘             │   │
│  │  ┌─────────────────────────────────────────────────────────────────┐  │   │
│  │  │  Score Computation: Q·K^T with scaling                         │  │   │
│  │  │  Softmax: Tree-reduction, FP32 accumulator                     │  │   │
│  │  │  Output: Attention weights · V                                  │  │   │
│  │  └─────────────────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│  │ 4MB SRAM    │  │Weight Cache │  │ KV Cache    │  │ Act Buffer  │        │
│  │  (Local)    │  │   512 KB    │  │   512 KB    │  │   512 KB    │        │
│  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘        │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 5.3 DNPU Performance Targets

| Metric | Value |
|--------|-------|
| INT8 Throughput | 192 TOPS @ 1GHz |
| FP16 Throughput | 96 TFLOPS |
| BF16 Throughput | 96 TFLOPS |
| FP32 Throughput | 48 TFLOPS |
| Transformer Attention | 64 heads parallel |
| On-chip Memory | 32 MB |
| KV-Cache | 8 MB |
| Sparsity Support | 2:4 structured |
| Effective TOPS (sparse) | 384 TOPS |

---

## 6. Memory Subsystem

### 6.1 DDR5 Controller Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                       DDR5 MEMORY CONTROLLER                                │
├─────────────────────────────────────────────────────────────────────────────┤
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                    MEMORY CONTROLLER HUB                               │  │
│  │  AXI5 Slave Interface (512-bit @ 1GHz)                                │  │
│  │  Address Remap, Memory Scheduling, QoS                                │  │
│  └──────────────────────────────┬────────────────────────────────────────┘  │
│                                 │                                           │
│  ┌──────────┬──────────┬────────┴────────┬──────────┬──────────┐          │
│  │ Channel 0│ Channel 1│    Channel 2    │ Channel 3│ Channel 4│          │
│  │  DDR5    │  DDR5    │     DDR5        │  DDR5    │  DDR5    │          │
│  │  16GB    │  16GB    │     16GB        │  16GB    │  16GB    │          │
│  └──────────┴──────────┴─────────────────┴──────────┴──────────┘          │
│  ┌──────────┬──────────┬─────────────────────────────────────────┐         │
│  │ Channel 5│ Channel 6│         Channel 7                       │         │
│  │  DDR5    │  DDR5    │          DDR5                           │         │
│  │  16GB    │  16GB    │          16GB                           │         │
│  └──────────┴──────────┴─────────────────────────────────────────┘         │
│                                                                             │
│  Total: 8 channels x 16GB = 128 GB                                         │
│  Bandwidth: 8 x 6400 MT/s x 8 bytes = 409.6 GB/s                           │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 6.2 Memory Controller Features

| Feature | Specification |
|---------|--------------|
| Protocol | DDR5-6400 |
| Channels | 8 independent |
| Data Width | 64-bit per channel (ECC: 72-bit) |
| Burst Length | BL16 |
| Bank Architecture | 8 bank groups x 4 banks |
| Refresh | Fine Granularity Refresh (FGR) |
| Power Management | DPD, PPD, CKE power down |
| ECC | On-die ECC + Side-band ECC |
| Reordering | Read-write grouping, page management |

### 6.3 Address Map

```
Memory Map (64-bit physical address):
┌─────────────────────────────────────────────────────────────────┐
│ [63:48] Reserved                                                │
│ [47:40] Channel Select (8 channels)                            │
│ [39:28] Rank/Bank Group/Bank                                    │
│ [27:14] Row Address                                             │
│ [13:4]  Column Address                                          │
│ [3:0]   Byte Offset                                             │
└─────────────────────────────────────────────────────────────────┘

SoC Address Map:
0x0000_0000_0000 - 0x000F_FFFF_FFFF : DDR Memory (128GB)
0x0010_0000_0000 - 0x001F_FFFF_FFFF : Reserved
0x0100_0000_0000 - 0x0100_000F_FFFF : Boot ROM (1MB)
0x0100_0100_0000 - 0x0100_010F_FFFF : Local SRAM (1MB)
0x0200_0000_0000 - 0x0200_FFFF_FFFF : NPU Register Space
0x0300_0000_0000 - 0x0300_FFFF_FFFF : DNPU Register Space
0x0400_0000_0000 - 0x0400_000F_FFFF : Peripheral Space
```

---

## 7. Interconnect Fabric

### 7.1 Network-on-Chip (NoC) Topology

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    MESH NETWORK-ON-CHIP (4x4)                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│    ┌───────┐    ┌───────┐    ┌───────┐    ┌───────┐                       │
│    │ CPU   │    │ CPU   │    │ NPU   │    │ NPU   │                       │
│    │Core 0-1│───│Core 2-3│───│Eng 0-1│───│Eng 2-3│  Row 0                 │
│    └───┬───┘    └───┬───┘    └───┬───┘    └───┬───┘                       │
│        │            │            │            │                             │
│    ┌───┴───┐    ┌───┴───┐    ┌───┴───┐    ┌───┴───┐                       │
│    │ CPU   │    │ CPU   │    │DNPU   │    │DNPU   │                       │
│    │Core 4-5│───│Core 6-7│───│Eng 0-1│───│Eng 2-3│  Row 1                 │
│    └───┬───┘    └───┬───┘    └───┬───┘    └───┬───┘                       │
│        │            │            │            │                             │
│    ┌───┴───┐    ┌───┴───┐    ┌───┴───┐    ┌───┴───┐                       │
│    │ L3    │    │ L3    │    │DNPU   │    │DNPU   │                       │
│    │Cache 0│───│Cache 1│───│Eng 4-5│───│Eng 6-7│  Row 2                   │
│    └───┬───┘    └───┬───┘    └───┬───┘    └───┬───┘                       │
│        │            │            │            │                             │
│    ┌───┴───┐    ┌───┴───┐    ┌───┴───┐    ┌───┴───┐                       │
│    │Memory │    │Memory │    │Periph │    │Periph │                       │
│    │Ctrl 0-3│───│Ctrl 4-7│───│Block 0│───│Block 1│  Row 3                 │
│    └───────┘    └───────┘    └───────┘    └───────┘                       │
│                                                                             │
│    Router Links: 512-bit wide, 1 GHz, 64 GB/s per direction                │
│    Total Bisection Bandwidth: 256 GB/s                                      │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 7.2 Protocol Stack

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        PROTOCOL LAYERING                                    │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                    COHERENCE LAYER (CHI/ACE)                        │   │
│  │  - Cache line states (MESI)                                         │   │
│  │  - Snoop operations                                                 │   │
│  │  - Atomic transactions                                              │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                    TRANSACTION LAYER (AXI5)                         │   │
│  │  - Read/Write channels                                              │   │
│  │  - Atomic operations                                                │   │
│  │  - QoS signaling                                                    │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                    NETWORK LAYER (NoC)                              │   │
│  │  - Packet routing                                                   │   │
│  │  - Virtual channels                                                 │   │
│  │  - Flow control                                                     │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                    PHYSICAL LAYER                                    │   │
│  │  - 512-bit data path                                                │   │
│  │  - Clock domain crossing                                            │   │
│  │  - Reset synchronization                                            │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 8. Peripheral Subsystem

### 8.1 PCIe Gen5 Controller

| Feature | Specification |
|---------|--------------|
| Lanes | x16 (configurable as x8x8, x4x4x4x4) |
| Data Rate | 32 GT/s per lane |
| Bandwidth | 64 GB/s (bidirectional) |
| Protocol | PCIe 5.0, CXL 2.0 ready |

### 8.2 USB4 Controller

| Feature | Specification |
|---------|--------------|
| Ports | 4x USB4 ports |
| Speed | 40 Gbps per port |
| Protocol | USB4, Thunderbolt 3 compatible |
| Power | USB PD 3.0 (100W) |

### 8.3 Display Controller

| Feature | Specification |
|---------|--------------|
| Outputs | 2x HDMI 2.1, 2x DisplayPort 2.0 |
| Resolution | Up to 8K@120Hz |
| Color | HDR, 12-bit color depth |

---

## 9. RTL File Structure

```
soc_rtl/
├── rtl/
│   ├── common/
│   │   ├── soc_defines.vh          // Global defines
│   │   ├── soc_params.vh           // Parameters
│   │   ├── soc_pkg.sv              // SystemVerilog packages
│   │   ├── tech_macros.vh          // Technology-specific macros
│   │   └── generic_lib/            // Generic cells
│   │       ├── sync_fifo.sv
│   │       ├── async_fifo.sv
│   │       ├── ram_1r1w.sv
│   │       ├── ram_2r2w.sv
│   │       └── clock_gate.sv
│   │
│   ├── cpu/
│   │   ├── riscv_core/
│   │   │   ├── riscv_core_top.sv
│   │   │   ├── if_stage.sv
│   │   │   ├── id_stage.sv
│   │   │   ├── rename_stage.sv
│   │   │   ├── issue_stage.sv
│   │   │   ├── ex_stage.sv
│   │   │   ├── wb_stage.sv
│   │   │   ├── branch_pred.sv
│   │   │   ├── rob.sv
│   │   │   └── phys_reg_file.sv
│   │   ├── cache/
│   │   │   ├── l1icache.sv
│   │   │   ├── l1dcache.sv
│   │   │   ├── l2cache.sv
│   │   │   └── l3cache.sv
│   │   ├── mmu/
│   │   │   ├── tlb.sv
│   │   │   ├── ptw.sv
│   │   │   └── mmu_top.sv
│   │   ├── fpu/
│   │   │   ├── fpu_top.sv
│   │   │   ├── fp_add.sv
│   │   │   ├── fp_mul.sv
│   │   │   └── fp_div.sv
│   │   └── cpu_complex.sv
│   │
│   ├── npu/
│   │   ├── npu_top.sv
│   │   ├── npu_ctrl.sv
│   │   ├── tensor_engine/
│   │   │   ├── tensor_core.sv
│   │   │   ├── systolic_array.sv
│   │   │   ├── mac_array.sv
│   │   │   └── activation_unit.sv
│   │   ├── npu_dma.sv
│   │   ├── npu_sram.sv
│   │   └── npu_interconnect.sv
│   │
│   ├── dnpu/
│   │   ├── dnpu_top.sv
│   │   ├── dnpu_ctrl.sv
│   │   ├── dle_engine/
│   │   │   ├── dle_core.sv
│   │   │   ├── attention_unit.sv
│   │   │   ├── sparse_engine.sv
│   │   │   └── softmax_unit.sv
│   │   ├── transformer_accel.sv
│   │   ├── dnpu_dma.sv
│   │   └── dnpu_sram.sv
│   │
│   ├── memory/
│   │   ├── ddr5_ctrl/
│   │   │   ├── ddr5_controller.sv
│   │   │   ├── ddr5_phy.sv
│   │   │   ├── ddr5_scheduler.sv
│   │   │   └── ddr5_channel.sv
│   │   └── mem_arbiter.sv
│   │
│   ├── interconnect/
│   │   ├── noc_top.sv
│   │   ├── noc_router.sv
│   │   ├── noc_interface.sv
│   │   ├── axi5_to_noc.sv
│   │   └── coherence_ctrl.sv
│   │
│   ├── peripherals/
│   │   ├── periph_subsystem.sv
│   │   ├── pcie_ctrl.sv
│   │   ├── usb4_ctrl.sv
│   │   ├── display_ctrl.sv
│   │   ├── gpio.sv
│   │   ├── i2c.sv
│   │   ├── spi.sv
│   │   └── uart.sv
│   │
│   └── soc_top.sv
│
├── verification/
│   ├── tb/
│   │   ├── soc_tb_top.sv
│   │   ├── cpu_tb.sv
│   │   ├── npu_tb.sv
│   │   └── dnpu_tb.sv
│   └── tests/
│       ├── cpu_tests/
│       ├── npu_tests/
│       └── system_tests/
│
├── scripts/
│   ├── synthesis/
│   └── simulation/
│
└── docs/
    └── SOC_ARCHITECTURE_SPEC.md
```

---

## 10. Verification Strategy

### 10.1 Verification Levels

1. **Unit Level**: Individual module verification
2. **Subsystem Level**: CPU, NPU, DNPU, Memory verification
3. **System Level**: Full SoC integration verification
4. **Emulation**: FPGA prototype verification

### 10.2 Testbench Architecture

- UVM-based verification environment
- Constrained-random testing
- Coverage-driven verification
- Formal verification for critical paths

---

## 11. Implementation Notes

### 11.1 Timing Targets

| Clock Domain | Target Frequency | Target Corner |
|--------------|------------------|---------------|
| CPU Core | 3.0 GHz | SS, 0.72V, -40C |
| L2/L3 Cache | 1.5 GHz | SS, 0.72V, -40C |
| NPU/DNPU | 1.0 GHz | SS, 0.75V, -40C |
| NoC | 1.0 GHz | SS, 0.80V, -40C |
| DDR5 PHY | 3.2 GHz (DDR) | SS, 1.1V, -40C |

### 11.2 Power Targets

| Component | Active Power | Idle Power |
|-----------|-------------|------------|
| CPU Complex | 80W | 5W |
| NPU | 20W | 0.5W |
| DNPU | 40W | 1W |
| Memory | 30W | 2W |
| NoC + Peripherals | 15W | 1W |
| **Total** | **185W** | **9.5W** |

---

*Document Version: 1.0*
*Last Updated: 2024*
