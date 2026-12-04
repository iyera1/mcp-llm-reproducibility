# Can AI-Assisted Trial Simulation Be Trusted?
### Reproducibility of appendMCP and a Framework for MCPMod Dose-Finding

Ananya Iyer · Advisor: Valeriy R. Korostyshevskiy
Department of Biostatistics, Bioinformatics, and Biomathematics, Georgetown University Medical Center
Practicum poster, December 2026

This repository holds the code, configurations, AI-agent prompt and results behind the poster.
All data are **simulated**; no patient data are used.

---

## What is tested

[appendMCP](https://github.com/johnsonandjohnson/appendMCP) is an R package, developed by J&J,
for simulating Phase III designs that use graphical multiple testing procedures. Each scenario is
one configuration object, and its developers describe an AI layer that edits configurations from
plain language and an agent pipeline that builds scenario grids, runs simulations and writes
reports (Grayling & Tymofyeyev, ISBS 2026 [1], slides 19–28). This project asks whether that workflow is reproducible, then applies the same
pattern to MCPMod dose-finding.

| Test | Question | Script |
|---|---|---|
| **Test 1 – Seed** | Do identical runs give identical results, with and without a fixed seed? | `run_experiment.R` |
| **Test 2 – AI edits** | Do 5 independent AI agents make the same config edit from the same plain language request? | `run_experiment.R` |
| **Test 3 – Variability** | How does run-to-run variability depend on simulations per run (*B*) and sample size? | `run_variability.R` |
| **MCPMod prototype** | A reproducible scenario framework on DoseFinding (seeded configs, change log, rerun check) | `mcpmod_scenarios.R` |

## Repository layout

```
baseline/example_study.R      appendMCP's built-in example study (unedited)
agents/AGENT_PROMPT.md        the prompt given to every AI agent
agents/agent_01 … agent_05/   each agent's edited config for the 4 requests
edit_summary.csv              side-by-side summary of the agents' edits

run_experiment.R              Tests 1–2   -> results/partA_*, results/partB_*
run_variability.R             Test 3      -> results/variability_*
mcpmod_scenarios.R            MCPMod      -> scenario_results/
make_figures.R                all poster figures -> figures/

results/                      outputs of Tests 1–3 (+ session info)
scenario_results/             MCPMod grid: power by scenario, change log, configs (.rds), session info
figures/                      the four poster figures (PNG, 300 dpi)
poster/                       the final poster (PDF)
```

## How to reproduce

Run from the repository root (e.g. as an RStudio / Posit Cloud project):

```r
install.packages(c("remotes", "DoseFinding", "ggplot2"))
remotes::install_github("johnsonandjohnson/appendMCP@93cd574a2182c0cd86d27ac7e7a80c7e2f0dfb7c")  # commit 93cd574, the version used here

source("run_experiment.R")    # Tests 1–2
source("run_variability.R")   # Test 3 (60 runs; slow)
source("mcpmod_scenarios.R")  # MCPMod prototype (seconds; ends with a rerun check)
source("make_figures.R")      # rebuilds every figure from the saved results
```

`make_figures.R` only reads saved results, so the figures can be rebuilt without rerunning the
simulations. Test 3 deliberately runs **without a fixed seed**; each run's seed is still recorded
in `results/variability_runs.csv`, so any single run can be reproduced.

## Key results

- **Test 1 – Seed.** Without a seed, two identical runs differed by up to 0.7 percentage points of
  power; with a fixed seed, by 0. appendMCP neither sets nor records a seed.
- **Test 2 – AI edits.** Precise requests (events and simulations, hazard ratio, sample size) gave
  identical edits across all 5 agents. "Set equal weights" split the agents 3 vs 2:
  (1/3, 1/3, 1/3) vs (0.5, 0.5, 0). EFS power was 48% vs 13% at the first analysis and 95% vs 85%
  at the final; CR and OS power changed by ≤1.4 percentage points (≤0.5 at the final). For
  "Increase the sample size to 660", all agents changed enrollment: final power was unchanged
  (≤0.1 percentage point) and success came 2–3 months earlier.
- **Test 3 – Variability.** Run-to-run SD matched the Monte Carlo SE, √(p̂(1 − p̂)/B), on average:
  ~1.0 percentage point at B = 1,000 vs ~0.3 at B = 10,000 (3.2× smaller, as theory predicts for
  10× more simulations: √10 ≈ 3.2). Raising the CR sample size from 400 to 600 raised CR power from
  84.5% to 95.5%; OS and EFS changed by <1 percentage point, smaller than the run-to-run noise at
  B = 1,000.
- **MCPMod prototype.** With max effect 0.15, worst-case power across candidate dose-response
  shapes was 76% at 60/arm, 82% at 70/arm and 89% at 90/arm, so 70/arm gives ≥80% under every
  shape; with 0.10, even 120/arm reached only 72%. Each of the 10 scenarios is saved with its seed
  and change log, and a rerun reproduced exactly (the script reruns scenario 1 from scratch and
  stops unless its power is identical).

## Software

R 4.6.1 and 4.6.2 (R was updated between runs) on Posit Cloud; appendMCP 0.3.0;
DoseFinding 1.4-2. Exact package versions are in the `session_info*.txt` files.

- **appendMCP** 0.3.0, commit `93cd574` (14 Aug 2026): Tymofyeyev Y, Grayling M. *appendMCP: Tools
  for Defining Graphical Multiple Testing Procedures in Group Sequentially Designed Trials*. R package,
  Johnson & Johnson. https://github.com/johnsonandjohnson/appendMCP (licence: GPL-3).
  A later commit (`08b8ed2`, 12 Nov 2026, still version 0.3.0) changed the built-in example to test OS
  with a weighted log-rank test (`cpw(6)`), so install the pinned commit above to reproduce these results.
- **DoseFinding** 1.4-2: see reference [5].

`baseline/example_study.R` is appendMCP's built-in example configuration
(`inst/config_repository/example_study.R` at commit `93cd574`, unchanged), and the configs in
`agents/` are AI-made edits of it. They are included here, with credit to the appendMCP authors, under appendMCP's
GPL-3 licence.

The AI-agent step was run interactively with one model (Claude); the GPT-5.1 app and agent
pipeline described for appendMCP are not public.

## References

1. Grayling M, Tymofyeyev Y (2026). *Practical implementation of graphical multiple testing procedures in group-sequential designs* [conference presentation]. ISBS 2026 – The 8th International Symposium on Biopharmaceutical Statistics, Madrid, Spain, 15 October 2026. The appendMCP workflow and its AI layer are described on slides 19–28 ("Repetitive scenario processing" to "What this changes"). appendMCP R package: https://github.com/johnsonandjohnson/appendMCP
2. Bretz F, Pinheiro JC, Branson M (2005). Combining multiple comparisons and modeling techniques in dose-response studies. *Biometrics* 61:738–748.
3. Pinheiro J, Bornkamp B, Glimm E, Bretz F (2014). Model-based dose finding under model uncertainty using general parametric models. *Stat Med* 33:1646–1661.
4. Maurer W, Bretz F (2013). Multiple testing in group sequential trials using graphical approaches. *Stat Biopharm Res* 5:311–320.
5. Bornkamp B et al. DoseFinding: Planning and Analyzing Dose Finding Experiments. R package (sample-size vignette used as base design).
6. Dmitrienko A, Paux G. MCPModPack: Simulation-Based Design and Analysis of Dose-Finding Trials. R package.
