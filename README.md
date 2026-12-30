# Asynchronous FIFO

A parameterized dual-clock FIFO written in SystemVerilog, designed to transfer data between independent clock domains. The project demonstrates Gray-code pointers, clock domain crossing (CDC), and self-checking RTL verification.

## Architecture

- Independent write and read clock domains.
- Binary pointers for memory addressing, with an extra wrap bit.
- Registered Gray-code pointers and two-stage synchronizers in the receiving domains.
- Registered full and empty flags, computed using next pointers.
- Registered read output and protection against overflow and underflow.

```mermaid
flowchart LR
    W[Write pointer] --> WG[Write Gray register]
    WG --> RS[Read-domain synchronizer]
    RS --> E[Empty logic]
    R[Read pointer] --> RG[Read Gray register]
    RG --> WS[Write-domain synchronizer]
    WS --> F[Full logic]
    W --> M[Dual-clock storage]
    M --> D[Registered read data]
    R --> M
```

## Parameters

| Parameter | Default | Description |
|---|---:|---|
| DATA_WIDTH | 8 | Data width in bits |
| DEPTH | 16 | FIFO capacity; power of two, at least 4 |

Writes are accepted on a rising edge of wr_clk when wr_en is high and full is low. Reads are accepted on a rising edge of rd_clk when rd_en is high and empty is low.

The flags are conservative because remote pointer information is delayed by synchronization. Both domains must be reset together, with reset release synchronized locally. Independent resets during active transfers are not supported.

## Verification

The self-checking testbench uses independent clocks, driver tasks, write and read monitors, and a queue-based scoreboard. Tests include:

- Reset and flag initialization.
- Filling and draining the FIFO.
- Overflow and underflow attempts.
- Concurrent randomized reads and writes, followed by a final drain.
- Automatic error reporting, simulation timeout, and VCD waveform generation.

The default test clocks are 100 MHz and approximately 71.4 MHz, with a phase offset. If changing the clock parameters, keep their rising edges distinct to avoid races in the shared testbench queue.

## Run simulation

Requires Icarus Verilog with SystemVerilog support, and optionally GTKWave.

```sh
make
make wave
make clean
```

Alternatively:

```sh
iverilog -g2012 -s tb_asynch_fifo -o sim rtl/async_fifo.sv tb/tb_asynch_fifo.sv
vvp sim
gtkwave async_fifo.vcd
```

## FPGA implementation notes

RTL simulation does not model analog metastability. FPGA implementation requires appropriate CDC constraints, including Gray-bus timing/skew constraints, synchronizer placement, and validation of memory inference for the target device. No FPGA timing or utilization results are claimed.

## Project structure

```text
rtl/async_fifo.sv
tb/tb_asynch_fifo.sv
Makefile
README.md
```
