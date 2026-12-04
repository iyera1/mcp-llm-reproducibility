# Results

Outputs of the experiment scripts (Posit Cloud; appendMCP 0.3.0). Power is cumulative by
analysis; analysis 4 is the final analysis. "Points" are percentage points.

| File | From | Contents |
|---|---|---|
| `partA_seed.csv` | `run_experiment.R` | Test 1: two runs without and two with `set.seed()` (10,000 simulations each) |
| `partB_baseline.csv`, `partB_baseline_10000.csv` | `run_experiment.R` | Unedited example design, 1,000 and 10,000 simulations |
| `partB_llm_runs_long.csv`, `partB_llm_runs_wide.csv` | `run_experiment.R` | Test 2: results for each agent × request (one fixed seed) |
| `variability_runs.csv` | `run_variability.R` | Test 3: every run, with its recorded seed and run time |
| `variability_summary.csv` | `run_variability.R` | Test 3: mean, SD, range and Monte Carlo SE across the 10 runs |
| `session_info*.txt` | all | R and package versions for each run |

## Summary

**Test 1 — seed.** Two identical runs without a seed differed by up to 0.7 percentage points in
power (0.9 in the probability that all hypotheses succeed); with `set.seed()` they were identical.

**Test 2 — AI edits.**
- Requests 1, 2, 4: all five agents made identical edits and got identical results.
- Request 3 ("Set equal weights"): agents split between (1/3, 1/3, 1/3) and (0.5, 0.5, 0).
  EFS power: 48% vs 13% at the first analysis, 95% vs 85% at the final analysis.
  CR and OS power changed by ≤1.4 points (≤0.5 at the final analysis).
- Request 4 ("Increase the sample size to 660"): agents scaled enrollment; final power was
  unchanged (≤0.1 point) and success came 2–3 months earlier, because analyses are triggered at
  fixed patient and event counts.

**Test 3 — variability.** Over 10 unseeded runs per scenario, the run-to-run SD of final power
averaged ~1.0 point at 1,000 simulations and ~0.3 at 10,000 (3.2× smaller, as theory predicts for
10× more simulations: √10 ≈ 3.2),
matching the Monte Carlo SE √(p̂(1 − p̂)/B) on average. Raising the CR sample size from 400 to 600
raised CR power from 84.5% to 95.5%; OS and EFS changed by <1 point.

**Conclusion.** Results are reproducible only with a fixed seed, and AI edits only for precise
instructions. An AI-driven workflow needs the seed stored in the config, the agent to ask when a
request is ambiguous, human review of the config diff before running, and the Monte Carlo error
reported with every result.
