# Asynchronous FIFO Design and Verification

A parameterized **Asynchronous FIFO implemented in SystemVerilog** for reliable data transfer between independent read and write clock domains. The project includes synthesizable RTL, directed and self-checking verification testbenches, SystemVerilog Assertions (SVA), functional coverage, and saved simulation results.

## Project Overview

An asynchronous FIFO allows data to pass between logic blocks that operate on unrelated clocks. This implementation uses binary pointers for memory addressing and Gray-coded pointers for clock-domain crossing (CDC). Each Gray pointer is synchronized into the opposite clock domain using a two-stage synchronizer. The synchronized pointers are used to generate the `full` and `empty` status flags.

The top-level FIFO also uses separate reset-release synchronizers for the write and read clock domains.

## Features

- Parameterized data width, address width, and FIFO depth
- Independent write and read clocks
- Binary read and write pointers
- Gray-code pointer conversion for CDC
- Two-stage pointer synchronizers in both clock domains
- Asynchronous reset assertion and clock-synchronous reset deassertion per domain
- Full and empty flag generation
- Write and read acceptance gating to prevent pointer advancement on blocked operations
- Directed, scoreboard-based, randomized, stress, reset, and clock-variation tests
- SVA checks for Gray-pointer transitions, blocked operations, and reset behavior
- Functional coverage for write/read activity, status conditions, pointer wrap, and cross coverage

## Repository Structure

```text
async-fifo-systemverilog/
├── rtl/
│   ├── async_fifo.sv
│   ├── async_fifo_sync.sv
│   ├── async_fifo_memory.sv
│   ├── fifoschematic.png
│   ├── mermaid-diagram.png
│   └── schematic.pdf
├── tb/
│   ├── tb_async_fifo.sv
│   ├── tb_async_fifo_scoreboard.sv
│   ├── tb_async_fifo_random.sv
│   ├── tb_async_fifo_stress.sv
│   ├── tb_async_fifo_reset.sv
│   ├── tb_async_fifo_clock_variation.sv
│   ├── assertions/
│   │   ├── async_fifo_gray_assertions.sv
│   │   └── async_fifo_reset_assertions.sv
│   └── coverage/
│       └── async_fifo_coverage.sv
├── results/
│   └── simulation logs
├── docs/
│   └── verification_log.md
├── vivado_project/
│   └── async_fifo_vivado.xpr
└── README.md
```

## RTL Architecture

The design is organized into three RTL modules.

| Module | Responsibility |
|---|---|
| `async_fifo.sv` | Top-level FIFO. Handles reset synchronization, binary and Gray pointer state, accepted read/write operations, full/empty flags, and module interconnections. |
| `async_fifo_sync.sv` | Parameterized multi-stage synchronizer. Used as a two-stage synchronizer for each Gray-coded pointer crossing into the opposite clock domain. |
| `async_fifo_memory.sv` | FIFO storage. Performs synchronous writes on the write clock and provides an asynchronous read-data output. |

### Top-level hierarchy

```text
                         async_fifo
                              |
              +---------------+---------------+
              |               |               |
        u_rd_ptr_sync    u_wr_ptr_sync     u_fifo_mem
              |               |               |
       Read Gray pointer  Write Gray pointer  FIFO storage
       into wr_clk domain into rd_clk domain
```

### Pointer and flag operation

- The binary pointers address the FIFO memory and include an extra wrap bit.
- The next binary pointer advances only when its corresponding operation is accepted:
  - `write_accept = wr_en && !full && wr_rst_n`
  - `read_accept  = rd_en && !empty && rd_rst_n`
- The next Gray pointer is calculated as `gray = binary ^ (binary >> 1)`.
- The read Gray pointer is synchronized into the write clock domain and used for full detection.
- The write Gray pointer is synchronized into the read clock domain and used for empty detection.
- The full comparison inverts the two most significant bits of the synchronized read Gray pointer. The empty comparison checks whether the next read Gray pointer equals the synchronized write Gray pointer.

## Default Configuration

| Parameter | Default |
|---|---:|
| Data width | 8 bits |
| Address width | 4 bits |
| FIFO depth | 16 entries |
| Pointer width | 5 bits |

The RTL checks that the address width is at least 2 and that the configured depth is a power of two matching the address width.

## Verification

The repository contains separate testbenches for different verification goals. These are SystemVerilog testbenches; the project does not currently use a UVM class-based generator/driver/monitor environment.

| Testbench | Verification focus |
|---|---|
| `tb_async_fifo.sv` | Directed reset, FIFO fill/drain, full/empty detection, and overflow/underflow protection checks |
| `tb_async_fifo_scoreboard.sv` | Data ordering and read-data comparison using a reference queue |
| `tb_async_fifo_random.sv` | Randomized concurrent read/write traffic with a reference queue |
| `tb_async_fifo_stress.sv` | Sustained concurrent traffic, draining, and occupancy checks |
| `tb_async_fifo_reset.sv` | Reset behavior, including reset while data is stored and during traffic |
| `tb_async_fifo_clock_variation.sv` | FIFO operation with different read/write clock periods |

### Assertions

The assertion modules are located under `tb/assertions/`.

**`async_fifo_gray_assertions.sv`**
- Checks that the write Gray pointer changes by no more than one bit per update.
- Checks that the read Gray pointer changes by no more than one bit per update.
- Checks that the write pointer does not advance while the FIFO is full.
- Checks that the read pointer does not advance while the FIFO is empty.

**`async_fifo_reset_assertions.sv`**
- Checks assertion of the write-domain and read-domain resets.
- Checks reset release behavior in each clock domain.
- Checks the expected reset values of the write- and read-domain state.

### Functional coverage

The coverage module is located at `tb/coverage/async_fifo_coverage.sv`. It includes write- and read-domain covergroups for:
- Reset and operational activity
- Write/read enables and accepted transactions
- Full and empty conditions
- Write attempts while full and read attempts while empty
- Pointer wrap events
- Cross coverage of write activity with full status and read activity with empty status

Coverage percentages describe the bins defined in this coverage model; they should not be interpreted as proof that every possible FIFO behavior has been verified.

## Simulation Results

The repository includes saved logs under `results/`. The following are recorded simulation results, not claims of a fresh run performed while updating this README.

| Verification run | Recorded result |
|---|---|
| Directed test | PASS; reset, fill, full detection, overflow protection, drain, data ordering, empty detection, and underflow protection |
| Randomized test (seed 2026) | 437 accepted writes, 437 accepted reads, 437 data comparisons passed, maximum reference-queue occupancy 16, 0 remaining entries, 0 errors |
| Stress test | See `results/fifo_stress.log` |
| Reset test | See `results/reset_test.log` and `results/reset_sva_test.log` |
| Clock variation | See `results/clock_equal.log`, `results/clock_read_faster.log`, and `results/clock_write_faster.log` |
| Parameterized depth runs | See `results/depth8_seed1.log`, `results/depth16_seed1.log`, and `results/depth32_seed1.log` |
| Assertions and coverage | See the `random_sva`, `random_coverage`, and `random_cross_coverage` logs |

The documented baseline configuration uses an 8-bit data width, depth of 16, a 10 ns write-clock period, and a 14 ns read-clock period. Refer to each individual log for its exact test configuration and summary.

## Running the Simulation

The project was developed and simulated using **Cadence Xcelium 20.09-s012**. Testbench files are separate top-level simulations, so compile the RTL modules together with the selected testbench and any assertion or coverage modules instantiated by that testbench.

No common Makefile or simulator run script is currently included. Use the compile and run options appropriate for your installed simulator, and check the source testbench for its top-module name and required files.

## Tools and Concepts Demonstrated

- SystemVerilog RTL design
- Asynchronous FIFO architecture
- Clock-domain crossing (CDC)
- Gray-code pointer synchronization
- Reset synchronization
- Full/empty flag generation
- Self-checking SystemVerilog testbenches and reference-queue scoreboarding
- Constrained/randomized stimulus techniques
- SystemVerilog Assertions (SVA)
- Functional and cross coverage
- Cadence Xcelium and SimVision
- Vivado project integration

## Possible Future Enhancements

- Add a reproducible simulation script or Makefile
- Expand coverage closure and add additional corner-case scenarios
- Review and strengthen scoreboard concurrency handling
- Add synthesis reports and implementation metrics for documented target devices
- Develop a UVM-based verification environment
- Add automated regression execution through GitHub Actions

## Author

**Mohan Meesala**

M.Tech VLSI | RTL Design | Design Verification
