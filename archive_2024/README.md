# Files from the 2024 upload

These files keep their original content. Only line endings changed. The current testbench does not use them.

- `urgReport/`: the VCS coverage report of 17 May 2024. It shows a 74.40% score, but the design never received a complete byte in that run (`o_RX_DV` was never 1). Do not read the score as proof that the design works.
- `dump.vcd`: the waveform of the same run. The testbench in that run was a different version from the one uploaded three days later.
- `master_assertions.sv`: assertions for an SPI *master*. This repository has no SPI master, and the author of the file is not recorded.
- The other files are logs and settings that the tools wrote.
