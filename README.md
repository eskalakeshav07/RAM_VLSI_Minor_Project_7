# VLSI Minor Project 07: SystemVerilog Layered RAM Testbench

> ### ⭐ START HERE — How to Check the Live Demo in 30 Seconds ⭐
>
> **No software needed. No Verilog simulator needed. Just Chrome / Edge / Firefox.**
>
> **Step 1 — Open the live demo:**
> 1. Open the `sim/` folder on this GitHub page.
> 2. Click **`simulation.html`**.
> 3. Click the **Download / Raw** button (top-right of the file view, ⬇ icon) to save it to your PC.
>
> **Step 2 — Run it:**
> 4. Double-click the downloaded `simulation.html` — it opens directly in your browser (Chrome / Edge / Firefox).
>
> **Step 3 — Test the golden path:**
> 5. Set **Addr = 4**, **Data = A5**, click **▶ WRITE**.
> 6. Click **▶ READ** → expect **READ addr 4 = A5 — PASS**.
> 7. Scoreboard shows Writes=1, Reads=1, Errors=0, Verdict=PASS.
> 8. Click **Run EDA Tests** → all test rows PASS, Errors = 0.
>
> That's it — the live demo runs 100% offline. Verilog/SystemVerilog code is in `rtl/ram_dut.sv` and `tb/*.sv` if you want to re-run it in EDA Playground.

---

## 📌 Project Overview

**Minor Project 07 — SystemVerilog Layered RAM Testbench**

This repository contains the complete design, testbench, simulation proofs, and final submission report for **Minor Project 7: Layered RAM Testbench**, as per the UNLOX Company VLSI assignment brief (July).

The project implements a **synchronous single-port RAM, 16 words × 8 bits** (`clk, rst_n, cs, we, addr[3:0], wdata[7:0], rdata[7:0]`) and verifies it with a **layered, class-based SystemVerilog testbench**:

- **ram_transaction** — describes one operation (rand addr/data/operation)
- **ram_generator** — creates stimulus via mailbox (directed + random)
- **ram_driver** — drives DUT pins race-free via clocking block
- **ram_monitor** — samples real DUT pin activity (not generator intent)
- **ram_scoreboard** — reference memory model, expected-vs-actual comparison
- **ram_coverage** — functional covergroup (op × address region × data pattern)
- **ram_environment** — connects all components through mailboxes
- **ram_test** — directed, random, boundary, reset scenarios + PASS/FAIL
- **ram_if / tb_top** — interface with modports + DUT wiring + clock generation

**RAM contract:** registered read with 1-cycle latency; `rdata` holds when cs=0; synchronous reset clears `rdata` only (memory contents survive reset).

---

## 📁 Repository Structure

```text
RAM_VLSI_Minor_Project_7/
├── rtl/
│   └── ram_dut.sv              # 16x8 synchronous single-port RAM DUT (also copied as tb/tb_dut.sv)
├── tb/
│   ├── ram_if.sv               # Interface + clocking blocks + modports (Part 4)
│   ├── ram_transaction.sv      # Transaction class (Part 2)
│   ├── ram_generator.sv        # Generator class (Part 5)
│   ├── ram_driver.sv           # Driver class (Part 5)
│   ├── ram_monitor.sv          # Monitor class (Part 6)
│   ├── ram_scoreboard.sv       # Scoreboard + reference model (Part 7)
│   ├── ram_coverage.sv         # Functional coverage (Part 9)
│   ├── ram_environment.sv      # Environment class (Part 10)
│   ├── ram_test.sv             # Test scenarios (Parts 8 & 10)
│   ├── tb_top.sv               # Top-level clock, DUT, test launch (Part 4)
│   ├── tb_dut.sv               # DUT instance file (requested naming)
│   └── ram_tb_combined.sv      # Single combined file for EDA Playground
├── sim/
│   ├── simulation.html         # Interactive browser-based live demo (no simulator needed)
│   ├── ram_tb.vcd              # Raw waveform dump from simulation
│   ├── wave_ram_directed.png   # Waveform proof: directed A5h@4 read test
│   └── wave_ram_ascending.png  # Waveform proof: 16 addresses ascending
├── VLSI_Minor_Project_7_Report.pdf   # Print-ready submission report
└── 20684433-Minor_Project_07_VLSI_July.pdf  # Assignment brief
```

---

## 📊 Simulation Waveform Proof

![Directed Write A5h to addr 4, then READ](sim/wave_ram_directed.png)

![16 Addresses Ascending Write then Read](sim/wave_ram_ascending.png)

**Scoreboard results:** Total writes = 756, Total reads = 282, Comparisons = 282, Errors = **0**, Verdict = **PASS**.

---

## 🚀 How to Run & Verify

### 1. Interactive Browser Demo (No Simulator Needed)
Open `sim/simulation.html` directly in any web browser:
* Type hex Addr/Data, click WRITE then READ on the same address → scoreboard verifies.
* Click **Run EDA Tests** to verify all test cases automatically.

### 2. EDA Playground (SystemVerilog)
1. Visit [EDA Playground](https://www.edaplayground.com/).
2. Select **Language:** SystemVerilog, **Compiler:** Icarus Verilog / any SV compiler.
3. Paste `rtl/ram_dut.sv` into the **Design** pane.
4. Paste `tb/*.sv` (or `tb/ram_tb_combined.sv` for one file) into the **Testbench** pane.
5. Check **Open EPWave after run**, then click **Run**.

### 3. Report
The final submission report is `VLSI_Minor_Project_7_Report.pdf` (includes code listings, scoreboard results, and embedded waveform evidence images).

---

## 📜 License & Acknowledgments
Developed as part of the VLSI Design Minor Project curriculum. Brief provided by UNLOX Company (Minor Project 07, VLSI — July).
