# UVM Verification of SPI Slave IP Design

A UVM testbench for an SPI slave written in Verilog. It checks every byte in both directions, in all four SPI modes.

The project started as a course project in May 2024. In December 2026 the testbench was repaired: the old scoreboard printed values but compared nothing. The design under test is third-party code from Nandland.

## Results

Measured with Verilator 5.054 on 27 December 2026. One run sends 48 corner-value frames and 600 random frames.

| Run | Command | Result |
|---|---|---|
| Fixed design | `make` | **Pass.** 7,332 checks, 0 failures (seed 1). Seeds 2, 3 and 4 also pass |
| Original Nandland design | `make original` | **Fail.** 4,582 of 7,331 checks fail |
| 8 faults added on purpose | `make faults` | **8 of 8 caught** by the scoreboard. The control run with no fault passes |

**Coverage of the fixed design, seed 1**

| Type | Result |
|---|---|
| Functional coverage | 100% of the bins in `spi_coverage.sv` |
| Line, branch and expression | 100% |
| Toggle | 97.6% (123 of 126) |

Code coverage counts the design file only, with its four copies added together.

The three missing toggles are the reset going low again, which this test never does, and two signals that are constant in each copy of the design.

### Bugs found in the original design

The testbench found that the original `SPI_Slave.v` follows the SPI mode table only in part:

| Mode | Receive (MOSI) | Transmit (MISO) |
|---|---|---|
| 0 | pass | **fail** |
| 1 | pass | **fail** |
| 2 | **fail** | **fail** |
| 3 | **fail** | pass |

1. **Clock polarity is ignored.** Modes 2 and 3 read MOSI on the wrong clock edge.
2. **MISO is one bit late in modes 0, 1 and 2.** In the first byte of a frame the master reads bit 7 twice and misses bit 0. In modes 0 and 1, MISO also changes on the same edge on which the master reads it.

The second bug can hide. In mode 0, a master that reads MISO just after the clock edge gets the right byte. The monitor here reads the value just before the edge, as the SPI mode table requires.

Similar problems are reported in the original project: [issue 11](https://github.com/nandland/spi-slave/issues/11) and [pull request 12](https://github.com/nandland/spi-slave/pull/12). `Codes/design_fixed.sv` has three small changes, each marked `FIX`. To see them:

```bash
diff Codes/design.sv Codes/design_fixed.sv
```

## How to run

You need [Verilator](https://verilator.org) 5.054, [Z3](https://github.com/Z3Prover/z3) for the random constraints, and the Accellera UVM library. On macOS:

```bash
brew install verilator z3
git clone --depth 1 --branch 2020.3.1 https://github.com/accellera-official/uvm-core.git
make
make original
make faults
make coverage
```

Results go to `build/<run>/run.log`. Verilator cannot build in a path that contains a space, so in that case they go to `~/.cache/spi_uvm_build/` instead.

To use a UVM copy in another folder, run `make UVM_HOME=/path/to/uvm-core`. To change the test, use `make SEED=7 FRAMES=1000`.

Only Verilator has been tested. The code uses standard SystemVerilog, but it has not been run on VCS, Questa or Xcelium since the repair.

## How the testbench works

Four copies of the design share one SPI bus, one copy per SPI mode. Each copy has its own chip select, so one simulation covers all four modes.

```
sequences -> sequencer -> driver -> SPI bus + host pins -> 4 x SPI_Slave
                                          |
                                       monitor
                                       /     \
                              scoreboard     coverage
```

- **Transaction:** one frame. Chip select goes low, 1 to 8 bytes move in both directions, and chip select goes high.
- **Driver:** makes the SPI clock, MOSI and chip select, and loads each transmit byte with `i_TX_DV`.
- **Monitor:** rebuilds bytes from the pins only. It does not know what the driver meant to send.
- **Scoreboard:** compares MOSI with `o_RX_Byte`, and the loaded byte with MISO. The test also fails if a byte is lost, if an extra byte appears, or if nothing is checked.
- **Coverage:** all 256 byte values in each direction, corner values in every mode, position in the frame (back-to-back bytes) and the gap between frames.
- **Assertions:** nine timing rules, attached to the design with `bind`. Each one was seen to fail on a deliberate error: four with the patches in `faults/`, and five with temporary changes that are not in this repository.

## Files

| Path | Content |
|---|---|
| `Codes/design.sv` | Original Nandland design, code unchanged |
| `Codes/design_fixed.sv` | The same design with three fixes |
| `Codes/interface.sv` | SPI interface and clocking blocks |
| `Codes/spi_pkg.sv` | Package that includes all the UVM classes |
| `Codes/spi_*.sv` | UVM classes, one file each |
| `Codes/assertions.sv` | Assertions and the `bind` line |
| `Codes/spi_top_testbench.sv` | Top module: clock, interface, four designs |
| `Codes/SPI_Explain2.sv` | 2024 notes about the design, not compiled |
| `faults/` | Eight patches that break the design, and the script that runs them |
| `scripts/` | Script that prints code coverage for the design file |
| `archive_2024/` | Reports and logs from 2024, not used now |

## What was wrong in 2024

| Problem | Cause | Repair |
|---|---|---|
| The scoreboard never failed | It printed values and compared nothing | It now compares both directions and checks the number of bytes |
| The saved run stopped after 920 clocks | No `timescale` was set, so one time unit was one second. The saved waveform file says `1s`. UVM stops a test after 9,200 seconds by default, and one clock was 10 units | `timescale 1ns/1ps` and a 100 ms limit |
| The saved run never received a byte | Chip select went high after 5 SPI clocks, but a byte needs 8 | The driver now makes the SPI clock and sends 8 pulses for each byte |
| The uploaded code gave wrong bytes | The SPI clock ran freely, so one extra edge moved every byte by one bit | Same repair |
| The assertions were not connected | No `bind` | Rewritten and bound to the design |
| The design had no credit | | Credit and licence added |

The uploaded code was not the same version as the saved run. In December 2026 it was run in Verilator, with the time unit set to 1 ns and one small change so that it compiles. None of the 999 bytes that could be compared was correct, and the old scoreboard reported no error.

## Not covered

- Reset in the middle of a test.
- SPI clock speeds other than `i_Clk` / 8.
- Other times for loading a transmit byte. The driver always loads the next byte in the last half SPI clock of the byte before it.
- Chip select going high sooner than 4 `i_Clk` cycles after the last clock edge.
- Gaps between frames shorter than 4 or longer than 20 `i_Clk` cycles, except the short extra setup time before each frame.
- Unknown (`X`) and high-impedance (`Z`) values, because Verilator is mostly a two-state simulator. MISO going to `Z` is not checked.
- Chip select going high in the middle of a byte.

## Licence and credits

- **Design:** by Russell Merrick of [Nandland](https://github.com/nandland/spi-slave), MIT licence. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- **Notes:** `Codes/SPI_Explain2.sv` quotes code from another version of the same design.
- **Archive:** the author of `archive_2024/master_assertions.sv` is not recorded. The other archived files were written by Synopsys tools.
- **The testbench, scripts and patches:** MIT licence, see [LICENSE](LICENSE).
