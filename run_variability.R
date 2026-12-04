# appendMCP Monte Carlo variability experiment
# ------------------------------------------------------------------
# Question: when no seed is fixed, how much do the simulated results
# change from run to run, and how does that depend on
#   (a) the number of simulations (a simulation setting), and
#   (b) the trial's sample size (a design setting)?
#
# Design: every combination of
#   - CR analysis sample size: 400, 500 (original), 600 patients
#   - simulations per run:     1,000 and 10,000
# is run REPS = 10 times with a different random seed each time.
#
# "No seed" here means no FIXED seed: each run gets a fresh seed drawn
# from the clock, exactly like running without set.seed(). The seed is
# recorded anyway, so any single run can be reproduced later.
#
# Why the CR sample size: in this design the CR analysis happens when a
# fixed number of patients (500) is assessed, so changing that number
# changes the information and power. Changing enrollment alone does not
# (see request 4 in run_experiment.R).
#
# Usage: set this repository as the working directory, then
#        source("run_variability.R"). Results go to ./results/.
# ------------------------------------------------------------------

library(appendMCP)
dir.create("results", showWarnings = FALSE)

REPS        <- 10                  # runs per scenario
SIMS        <- c(1000L, 10000L)    # simulations per run
CR_SIZES    <- c(400, 500, 600)    # patients at the CR analysis

load_cfg <- function(path) {
  env <- new.env()
  sys.source(path, envir = env)
  get("example_study_config", envir = env)
}

oc <- function(cfg) {
  res <- process_config(cfg)
  t6a <- as.data.frame(res$tables$table6a)
  t6b <- as.data.frame(res$tables$table6b)
  rbind(
    data.frame(table = "6a_power", analysis = as.character(t6a$Analysis),
               metric = t6a$Metric, subset = t6a$`Hypothesis subset`,
               value = t6a$Value, stringsAsFactors = FALSE),
    data.frame(table = "6b_timing", analysis = "overall",
               metric = t6b$Metric, subset = t6b$`Hypothesis subset`,
               value = t6b$Value, stringsAsFactors = FALSE)
  )
}

base <- load_cfg("baseline/example_study.R")
cr_row <- which(base$analyses$endpoint == "CR")
stopifnot(length(cr_row) == 1)

scenarios <- expand.grid(cr_sample_size = CR_SIZES, sims = SIMS,
                         KEEP.OUT.ATTRS = FALSE)
cat("Scenarios:", nrow(scenarios), " x runs:", REPS,
    " = ", nrow(scenarios) * REPS, "simulation runs\n")

runs <- list()
for (s in seq_len(nrow(scenarios))) {
  cfg <- base
  cfg$analyses$sample_size[cr_row] <- scenarios$cr_sample_size[s]
  cfg$sims <- scenarios$sims[s]
  for (r in seq_len(REPS)) {
    # fresh seed each run (not fixed), recorded for traceability
    seed <- as.integer((as.numeric(Sys.time()) * 1000) %% .Machine$integer.max)
    set.seed(seed)
    t0 <- Sys.time()
    out <- oc(cfg)
    secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    runs[[length(runs) + 1]] <- data.frame(
      scenario = s, cr_sample_size = scenarios$cr_sample_size[s],
      sims = scenarios$sims[s], run = r, seed = seed, seconds = round(secs, 1),
      out, stringsAsFactors = FALSE)
    cat(sprintf("scenario %d (CR n = %d, sims = %d) run %2d  seed %d  %.0fs\n",
                s, scenarios$cr_sample_size[s], scenarios$sims[s], r, seed, secs))
    Sys.sleep(0.01)  # guarantees a different clock-based seed next run
  }
}
runs <- do.call(rbind, runs)
write.csv(runs, "results/variability_runs.csv", row.names = FALSE)

# ---------------- Summary across the 10 runs ---------------------------
key <- c("cr_sample_size", "sims", "table", "analysis", "metric", "subset")
summ <- aggregate(value ~ cr_sample_size + sims + table + analysis + metric + subset,
                  data = runs,
                  FUN = function(x) c(mean = mean(x), sd = sd(x),
                                      min = min(x), max = max(x)))
summ <- do.call(data.frame, summ)
names(summ) <- sub("^value\\.", "", names(summ))
summ$range <- summ$max - summ$min

# For power, the expected Monte Carlo standard error is sqrt(p(1-p)/sims).
# If the observed SD across runs matches it, the variation is pure
# simulation noise, and it shrinks as sims grows (10x sims -> ~3.2x smaller).
is_p <- summ$table == "6a_power"
summ$expected_mc_se <- NA
summ$expected_mc_se[is_p] <- sqrt(summ$mean[is_p] * (1 - summ$mean[is_p]) / summ$sims[is_p])

summ <- summ[order(summ$table, summ$metric, summ$subset, summ$analysis,
                   summ$cr_sample_size, summ$sims), ]
write.csv(summ, "results/variability_summary.csv", row.names = FALSE)
writeLines(c(capture.output(sessionInfo()),
             paste("appendMCP version:", as.character(packageVersion("appendMCP")))),
           "results/session_info_variability.txt")

# ---------------- Printed overview -------------------------------------
cat("\nFinal-analysis power for each hypothesis: mean and run-to-run SD\n")
final <- subset(summ, table == "6a_power" & analysis == "4" & metric == "Power")
print(final[, c("subset", "cr_sample_size", "sims", "mean", "sd",
                "expected_mc_se", "min", "max")], row.names = FALSE, digits = 3)

cat("\nLargest run-to-run range in any power value, by scenario\n")
print(aggregate(range ~ cr_sample_size + sims, data = subset(summ, table == "6a_power"),
                FUN = max), row.names = FALSE, digits = 3)
