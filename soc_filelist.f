//=============================================================================
// File: soc_filelist.f
// Description: File list for synthesis and simulation
// Version: 1.0
//=============================================================================

// Common definitions and packages
rtl/common/soc_defines.vh
rtl/common/soc_pkg.sv

// Generic library
rtl/common/generic_lib/sync_fifo.sv
rtl/common/generic_lib/async_fifo.sv
rtl/common/generic_lib/ram_1r1w.sv
rtl/common/generic_lib/ram_2r2w.sv
rtl/common/generic_lib/clock_gate.sv
rtl/common/generic_lib/reset_sync.sv

// CPU Core
rtl/cpu/riscv_core/riscv_core_top.sv
rtl/cpu/riscv_core/if_stage.sv
rtl/cpu/riscv_core/if2_stage.sv
rtl/cpu/riscv_core/id_stage.sv
rtl/cpu/riscv_core/rename_stage.sv
rtl/cpu/riscv_core/issue_stage.sv
rtl/cpu/riscv_core/ex_stage.sv
rtl/cpu/riscv_core/rob.sv
rtl/cpu/riscv_core/phys_reg_file.sv
rtl/cpu/riscv_core/branch_pred.sv
rtl/cpu/cpu_complex.sv

// NPU
rtl/npu/npu_top.sv
rtl/npu/npu_dma.sv
rtl/npu/tensor_engine/tensor_core.sv

// DNPU
rtl/dnpu/dnpu_top.sv
rtl/dnpu/dle_engine/dle_core.sv
rtl/dnpu/transformer_accel.sv

// Memory
rtl/memory/ddr5_ctrl/ddr5_controller.sv
rtl/memory/ddr5_ctrl/ddr5_channel.sv

// Interconnect
rtl/interconnect/noc_top.sv
rtl/interconnect/noc_router.sv

// Peripherals
rtl/peripherals/periph_subsystem.sv

// Top Level
rtl/soc_top.sv
