# CVA6 RISC-V Core — Full RTL-to-GDSII Physical Design on ASAP7 (7 nm)

![PDK](https://img.shields.io/badge/PDK-ASAP7%207nm-blue)
![Synthesis](https://img.shields.io/badge/Synthesis-Cadence%20Genus-orange)
![PnR](https://img.shields.io/badge/P%26R-Cadence%20Innovus%2025.10-orange)
![LEC](https://img.shields.io/badge/LEC-Conformal-orange)
![Clock](https://img.shields.io/badge/Clock-800%20MHz%20%40%20SS-green)
![Status](https://img.shields.io/badge/Status-GDSII%20complete-brightgreen)

Complete physical implementation of the **OpenHW CVA6** RISC-V application core (32-bit configuration `cv32a6_imac_sv32`) on the **ASAP7 7 nm predictive PDK**, from RTL to a DRC-clean, timing-closed GDSII.

Synthesis was scripted in Tcl. Floorplan, power planning and placement were done by hand in the Innovus GUI. CTS, routing and finishing were done step by step in the Innovus console, and every result was checked in the database.

---

## Table of contents
- [Results at a glance](#results-at-a-glance)
- [Design and technology](#design-and-technology)
- [Flow](#flow)
- [Stage-by-stage summary](#stage-by-stage-summary)
- [Key engineering problems and how I solved them](#key-engineering-problems-and-how-i-solved-them)
- [Known limitations](#known-limitations)
- [Tools](#tools)
- [Author](#author)

---

## Results at a glance

| Metric | Result |
|---|---|
| Target clock | **1250 ps (800 MHz)** at SS 0.63 V / 100 °C |
| Setup (post-route, OCV + CPPR, SI on) | **WNS +29 ps, 0 violating paths** (of 26,147) |
| Hold (post-route, FF 0.77 V / 0 °C) | **WNS +4 ps, 0 violating paths** |
| DRC (`verify_drc`) | **0** |
| Connectivity (signal + clock) | **0 opens, 0 warnings** |
| Power network | **0 opens** |
| Clock tree | 179 buffers, **skew 37 ps** |
| Die size | 232.5 × 232.2 µm (real) |
| Instances | 82,877 logic + 4,731 taps + 126,363 fillers/decaps + 32 SRAM macros |
| Routed wire | 2.57 m (only **1.098 ×** the half-perimeter lower bound), ~923k vias |
| Synthesis power | 97.83 mW (SS corner) |
| Equivalence (RTL vs netlist) | **LEC passed** (13,132 compare points) |
| Outputs | GDSII (114 MB), logical + physical netlists, final timing reports |

> ASAP7 provides 4×-scaled LEFs so that commercial tools can handle 7 nm geometry. Numbers in the stage tables below are in **4x LEF units** (real µm = ÷ 4). Timing values are real.

<p align="center">
  <img src="images/final_layout.png" alt="Final routed layout of CVA6 on ASAP7" width="600">
</p>
<p align="center"><em>Final routed layout (Innovus): I/O pins along the top edge, D-cache SRAM columns on the left, I-cache on the right, logic band with the clock tree in the middle, M1–M9 routing over the power grid.</em></p>

---

## Design and technology

| Item | Value |
|---|---|
| Core | OpenHW CVA6, `cv32a6_imac_sv32`: RV32IMAC, Sv32 MMU |
| Caches | 16 KB I-cache, 32 KB HPDcache D-cache |
| Memories | 32 SRAM macros (`fakeram7`: 8 × 512x64, 12 × 256x64, 8 × 256x32, 4 × 64x64) |
| I/O | 591 pins (520 of them AXI) |
| Standard cells | asap7sc7p5t, RVT + SLVT (multi-Vt) |
| Metal stack | M1–M9 for routing (M10 unusable: its spacing rule makes it a pad-only layer) |
| Corners | Setup SS 0.63 V / 100 °C; hold FF 0.77 V / 0 °C |

---

## Flow

```mermaid
flowchart LR
    A[RTL<br/>CVA6] --> B[Synthesis<br/>Genus, multi-Vt]
    B --> C[LEC<br/>Conformal]
    C --> D[Floorplan<br/>macros, halos, pins, taps]
    D --> E[Power plan<br/>ring, stripes, rails]
    E --> F[Placement<br/>+ pre-CTS opt]
    F --> G[CTS<br/>3 iterations, NDRs]
    G --> H[Post-CTS opt<br/>setup, DRV, hold]
    H --> I[Routing<br/>NanoRoute]
    I --> J[Post-route opt<br/>OCV + CPPR + SI]
    J --> K[Fillers + decaps]
    K --> L[DRC / connectivity<br/>final timing]
    L --> M[GDSII + netlists]
```

---

## Stage-by-stage summary

### 1. Synthesis (Genus) and LEC (Conformal)
| Run | Setup | Result |
|---|---|---|
| 1 | 1000 ps, RVT only | WNS −496.5 ps ✗ |
| 2 | 1600 ps, RVT only | met |
| 3 | 1250 ps, RVT + SLVT | met, but **97% SLVT cells** (leaky) |
| 4 | 1250 ps, RVT + SLVT, power effort high | **met, only 9.6% SLVT** ✓ |

- 77,997 cells; macros are 65.7% of the total area.
- LEC (RTL vs gate netlist): **passed**, 13,132 compare points, 0 non-equivalent.

### 2. Floorplan
- Core utilization 0.70, which gives a **standard-cell density of about 51%** once the macros and halos are taken out.
- **32 macros placed by hand:** D-cache on the left, I-cache on the right, all pins facing a central logic band. Edges are snapped to the site/row grid so no unusable slivers are left.
- Halos of 21 sites left/right and 2 rows top/bottom, which fully fill the macro channels.
- **591 I/O pins** on M5 along the top edge, in 8 functional groups (AXI channels, clock and reset in the middle).
- 4,731 well taps (25 µm real spacing).

<p align="center">
  <img src="images/floorplan_macros.png" alt="Macro floorplan" width="550">
</p>
<p align="center"><em>Macro floorplan: 8 D-cache data SRAMs and 8 directory SRAMs on the left, 4 TLB SRAMs at the top, 12 I-cache SRAMs on the right. All macro pin edges (yellow) face the central logic band; I/O pin groups run along the top edge.</em></p>

### 3. Power plan
- Power ring on M8/M9. Stripes: M6 (1.152 wide) and M5 (0.48 wide), both on a 21.6 pitch. M1 follow-pin rails.
- The first grid had **1,008 DRC violations** at the stripe-to-ring via stacks (M5/M6 width-table rules). Fixed by feeding M5 only through M6, which gave **0 DRC**.

<p align="center">
  <img src="images/power_grid.png" alt="Power grid" width="550">
</p>
<p align="center"><em>Power grid: horizontal M6 stripes (orange) and vertical M5 stripes on a 21.6 pitch, M1 follow-pin rails on every row (blue, dense enough to look solid), and the M8/M9 ring around the core. M5 stripes also cross the SRAMs to connect their power pins.</em></p>

### 4. Placement
- Timing-driven placement, overflow 0.01%/0.02%. Pre-CTS optimization, then refinePlace to legalize.

### 5. Clock tree synthesis (3 iterations, one variable changed per run)
| Version | Leaf route type | Worst SRAM clock slew | Skew |
|---|---|---|---|
| v1 | M3–M5 | 208 ps ✗ (limit 79) | 81 ps |
| v2 | M3–M7 | 132 ps ✗ | 37 ps |
| v3 | M3–M9 + **double-width NDR on M8/M9** | **80 ps** | **37 ps** ✓ |

- RVT-only clock tree, 100 ps max transition, 50 ps skew target, double-spacing NDR on the trunk.

<p align="center">
  <img src="images/clock_tree.png" alt="Clock tree (Clock Tree Debugger)" width="750">
</p>
<p align="center"><em>Clock Tree Debugger (SS corner). Vertical axis = clock arrival time in ps. The root is at 0 ps, buffer levels (green) at about 15–30, 60–80 and 110–130 ps, and all 12,600 sinks (red) arrive between about 175 and 210 ps. That narrow band is the 37 ps skew.</em></p>
- Post-CTS: switched to propagated clocks, **reduced hold uncertainty from 63 to 20 ps** (pre-CTS skew was being counted twice), then setup, DRV and hold optimization: setup 0.000 ps and hold +1 ps.

### 6. Routing
- Router: top layer **M9**, timing- and SI-driven, 8 threads.
- 6 min 17 s, **0 DRC after detail routing**, global overflow 0.10%.
- Post-route timing in **OCV + CPPR** with crosstalk (SI) on.
- Post-route optimization plus 3 hold passes with a **+5 ps hold target**: hold went from 225 failing paths to 0.

<p align="center">
  <img src="images/routing_zoom.png" alt="Routing close-up" width="750">
</p>
<p align="center"><em>Routing close-up (about 2 × 2 µm real) in the logic band: signal wires on several metal layers with vias, a clock net built by CTS (<code>CTS_69</code>, routed with a non-default rule), a VDD/VSS power-stripe pair, M1 power rails along the rows, and filler cells between the logic cells.</em></p>

### 7. Finishing
- **126,363 fillers and decaps** (RVT decaps take 86.5% of the free space) → 100% row fill, DRC still 0.
- GDSII stream-out with the ASAP7 layer map, merged with the standard-cell GDS at matching units (4,000 per µm).
- Final logical netlist (for LEC/STA) and physical netlist with power and fillers (for LVS).

---

## Key engineering problems and how I solved them

| Problem | Diagnosis | Fix / decision |
|---|---|---|
| Synthesis met timing but used 97% leaky SLVT cells | No leakage optimization | Power effort high → **9.6% SLVT** at the same timing |
| 1,008 power-grid DRCs | Auto via stacks from M5 to the ring broke the M5/M6 width-table and on-grid rules | Feed M5 through M6 only, stripes stop at the core edge → **0 DRC** |
| SRAM clock pins at 208 ps slew (limit 79) | Outer macro columns ~80 µm from the nearest legal buffer site: a wire-resistance problem | Leaf route type raised step by step, plus a **width-doubling NDR on M8/M9** → 80 ps, skew 81 → 37 ps |
| 11,770 hold violations after CTS | Worst −42 ps against a 63 ps margin, so every path passed without the margin: skew counted twice | Hold uncertainty 63 → 20 ps (setup kept at 63) → **0 violations, thousands of hold buffers avoided** |
| SRAM write-mask nets at 196 ps transition | One byte-enable drives 8 mask pins across a long wire | Net attributes: double-width NDR + M8/M9 preference on **137–158 nets** |
| Routing refused to start (NRDB-954) | One CTS clock net had been routed on M10 while the top layer was only a preference | Found it with `dbGet`, deleted only that net's routing, let it reroute within M9 |
| Post-route hold stuck just below 0 ps | ECO routing shifts slack by fractions of a ps after each fix | Hold target slack **+5 ps** (unit checked in the help: ns) → 0 violations |
| Routing tracks 11–17% coarser than the LEF pitch on M5–M9 | Tracks generated at floorplan time; power stripes, pins and clock routes already on that grid | Kept the tracks (changing them would put existing shapes off-grid; congestion only 0.02%) |

---

## Known limitations

Every item below was investigated and documented, not ignored:

- **One max-transition violation (−8 ps):** a write-mask net to the farthest SRAM. It is driven by the largest buffer, placed at the logic-band edge, routed on double-width M8/M9, and still about 79 µm (real) from the macro. There is no placement space between the macro columns for a repeater, so this is a **floorplan limitation**. Setup timing already includes this transition and passes.
- **SRAMs are abstract:** ASAP7 `fakeram7` macros are LEF + Liberty models only, with no layout, so they appear empty in the GDS. A real flow would merge the memory compiler's GDS.
- **112 dangling power-stripe ends:** the M5 stripe tips at the core edge, by design. There are 0 opens.
- **No signoff DRC/LVS deck** exists for ASAP7. Checks used Innovus `verify_drc` / `verifyConnectivity`.
- **No OCV derates:** there are no foundry OCV/AOCV tables for a predictive PDK. The setup uncertainty (63 ps) carries the margin.
- **Post-route LEC** (synthesis netlist vs final netlist) was prepared but not run within the project deadline.

---

## Tools

- **Cadence Genus**: logic synthesis (multi-Vt)
- **Cadence Conformal LEC**: logic equivalence checking
- **Cadence Innovus 25.10**: floorplan, power, placement, CTS (CCOpt), routing (NanoRoute), optimization, GDS export
- **ASAP7 PDK** (Arizona State University / ARM): 7 nm predictive FinFET kit
- **OpenHW CVA6**: open-source RISC-V core RTL

---

## Author

**Saifur Rahman**<br>
B.Sc. in Electrical & Electronic Engineering<br>
Chittagong University of Engineering and Technology (CUET)

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Saifur%20Rahman-blue?logo=linkedin)](https://www.linkedin.com/in/saifur-rahman-913b8624b/)
[![Email](https://img.shields.io/badge/Email-saifurrahman0428%40gmail.com-red?logo=gmail)](mailto:saifurrahman0428@gmail.com)
