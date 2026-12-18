# Scan-Chain Insertion and DFT Study (Verilog + Python)

A small educational study of **Design for Testability (DFT)**: a 4-flip-flop sequential design is converted
to a **muxed-scan** design, a scan chain is built, and shift/capture test patterns are applied in simulation.
A Python script generates the patterns and compares **expected vs. observed** responses to show that
**stuck-at faults are detected**.

## Design
- `rtl/seq_scan.v` - 4-bit sequential core. Each flop has a 2:1 mux in front of D (`scan_en` selects scan path or functional logic).
- Scan order: `scan_in -> q0 -> q1 -> q2 -> q3 -> scan_out`.
- `fault_sel` is a **simulation-only** hook that forces a net to 0/1 (stuck-at-0 / stuck-at-1). It is not part of real hardware.
- Faults modelled: stuck-at-0/1 on the four D nets (d0..d3) and on `dout` (10 faults in total).

## Test procedure (per pattern)
1. **Shift in** 4 bits (`scan_en=1`) to load the flop state.
2. **Capture**: `scan_en=0`, apply `din`, observe `dout`, pulse one clock.
3. **Shift out** 4 bits (`scan_en=1`) to read the captured state.

A fault is *detected* when the observed response differs from the fault-free expected response.

## How to run
Requirements: Icarus Verilog (`iverilog`, `vvp`), Python 3, optionally GTKWave.

```
python3 scripts/scan_flow.py gen 8                 # writes patterns.txt
iverilog -g2012 -o sim rtl/seq_scan.v tb/tb_scan.sv
vvp sim                                            # writes results.txt
python3 scripts/scan_flow.py compare               # expected vs observed + fault coverage
```
(On Windows use `python` instead of `python3` if needed.)

## Results
Paste the output of the `compare` step here, for example:

```
[fault-free] pattern 11110  expected dout=0 state=1100  observed dout=0 state=1100  OK 
[fault-free] pattern 00101  expected dout=0 state=1100  observed dout=0 state=1100  OK 
[fault-free] pattern 10111  expected dout=1 state=1011  observed dout=1 state=1011  OK 
[fault-free] pattern 10010  expected dout=1 state=1101  observed dout=1 state=1101  OK 
[fault-free] pattern 01001  expected dout=1 state=0101  observed dout=1 state=0101  OK 
[fault-free] pattern 00110  expected dout=1 state=1100  observed dout=1 state=1100  OK 
[fault-free] pattern 11101  expected dout=1 state=1110  observed dout=1 state=1110  OK 
[fault-free] pattern 01101  expected dout=1 state=1101  observed dout=1 state=1101  OK 
Fault-free scan chain: PASS

fault net   stuck  detected by pattern(s)                                  model agrees
1     d0    SA0    10111,10010,01001,01101                                 yes
2     d0    SA1    11110,00101,00110,11101                                 yes
3     d1    SA0    10111,11101                                             yes
4     d1    SA1    11110,00101,10010,01001,00110,01101                     yes
5     d2    SA0    11110,00101,10010,01001,00110,11101,01101               yes
6     d2    SA1    10111                                                   yes
7     d3    SA0    11110,00101,10111,10010,00110,11101,01101               yes
8     d3    SA1    01001                                                   yes
9     dout  SA0    10111,10010,01001,00110,11101,01101                     yes
10    dout  SA1    11110,00101                                             yes

Stuck-at fault coverage: 10/10 = 100.0%

```
![scan waveform](scan_waveform.png)
## Notes / limitations
- Educational study on a tiny design; no commercial ATPG or scan-insertion tool was used (the scan flops were inserted by hand).
- Fault model is stuck-at only, on a hand-picked set of nets.
