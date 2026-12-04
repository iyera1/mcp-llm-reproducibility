# MCPMod scenario grid: prototype of the appendMCP workflow on DoseFinding
# ------------------------------------------------------------------
# Pattern borrowed from appendMCP (Grayling & Tymofyeyev, ISBS 2026):
#   1. One config object fully describes the Phase II design.
#   2. A validated engine (DoseFinding) does all the statistics.
#   3. A "patch" changes only named fields; a grid of patches = a scenario study.
#   4. Every scenario stores its config, seed and results together.
# The AI's job (not included here) would be to turn a plain-English question
# into a grid of patches, and to ASK when the question is ambiguous.
#
# Base design: the example study from DoseFinding's "Sample size calculations
# for MCP-Mod" vignette (doses 0-100, sigma 0.34, max effect 0.15).
# ------------------------------------------------------------------

# install.packages("DoseFinding")
library(DoseFinding)

dir.create("scenario_results", showWarnings = FALSE)

# ---------------- 1. Base config ----------------------------------------
# Statistician-owned judgment calls are marked [STAT]: the AI may vary them
# only when explicitly asked, and must confirm values before running.
base_config <- list(
  seed       = 2026,
  doses      = c(0, 12.5, 25, 50, 100),
  allocation = c(1, 1, 1, 1, 1),            # relative group sizes
  n_per_arm  = 90,
  sigma      = 0.34,                         # residual SD
  alpha      = 0.05,                         # one-sided
  placebo    = 1.25,
  max_effect = 0.15,                         # [STAT] clinically relevant max effect
  candidates = list(                         # [STAT] candidate models + guesstimates
    emax      = c(2.6, 12.5),
    sigEmax   = c(30.5, 3.5),
    quadratic = -0.00776
  ),
  true_models = NULL                         # NULL = evaluate power under each candidate
)

# ---------------- 2. Validation -----------------------------------------
validate_config <- function(cfg) {
  stopifnot(
    is.numeric(cfg$seed), length(cfg$seed) == 1,
    cfg$doses[1] == 0, !is.unsorted(cfg$doses),
    length(cfg$allocation) == length(cfg$doses),
    cfg$n_per_arm > 0, cfg$sigma > 0,
    cfg$alpha > 0, cfg$alpha < 0.5,
    length(cfg$candidates) >= 1
  )
  invisible(TRUE)
}

# ---------------- 3. Patch: change only named fields --------------------
patch_config <- function(base, changes) {
  unknown <- setdiff(names(changes), names(base))
  if (length(unknown) > 0)
    stop("Unknown config field(s): ", paste(unknown, collapse = ", "))
  cfg <- base
  for (nm in names(changes)) cfg[[nm]] <- changes[[nm]]
  validate_config(cfg)
  cfg
}

# Human-readable record of what a patch changed (the "diff" to review)
config_diff <- function(base, cfg) {
  changed <- names(base)[!mapply(identical, base, cfg[names(base)])]
  if (length(changed) == 0) return("no change")
  paste(vapply(changed, function(nm)
    sprintf("%s: %s -> %s", nm, deparse1(base[[nm]]), deparse1(cfg[[nm]])),
    character(1)), collapse = "; ")
}

# ---------------- 4. Engine: power of the MCP step ----------------------
run_scenario <- function(cfg) {
  validate_config(cfg)
  # mvtnorm's multivariate t integration is randomized, so fix the RNG fully
  set.seed(cfg$seed, kind = "Mersenne-Twister",
           sample.kind = "Rejection", normal.kind = "Inversion")
  
  mods <- do.call(Mods, c(cfg$candidates,
                          list(doses = cfg$doses, placEff = cfg$placebo,
                               maxEff = cfg$max_effect)))
  alt  <- if (is.null(cfg$true_models)) mods else
    do.call(Mods, c(cfg$true_models,
                    list(doses = cfg$doses, placEff = cfg$placebo,
                         maxEff = cfg$max_effect)))
  
  w    <- cfg$allocation / sum(cfg$allocation)
  cont <- optContr(mods, w = w)
  n    <- round(cfg$n_per_arm * cfg$allocation)
  pw   <- powMCT(cont, alpha = cfg$alpha, altModels = alt,
                 n = n, sigma = cfg$sigma)
  
  data.frame(true_model = names(pw), power = as.numeric(pw),
             stringsAsFactors = FALSE)
}

# ---------------- 5. Grid: one row per scenario -------------------------
# Example question a user might type:
#   "How does power change with sample size and with a smaller effect?"
# An AI would translate it into this grid, then show it for approval.
grid <- expand.grid(n_per_arm  = c(30, 60, 70, 90, 120),
                    max_effect = c(0.10, 0.15),
                    KEEP.OUT.ATTRS = FALSE)

results <- list()
log     <- list()
for (i in seq_len(nrow(grid))) {
  changes <- as.list(grid[i, , drop = FALSE])
  cfg <- patch_config(base_config, changes)
  res <- run_scenario(cfg)
  res$scenario <- i
  results[[i]] <- cbind(grid[rep(i, nrow(res)), , drop = FALSE], res)
  log[[i]] <- data.frame(scenario = i, seed = cfg$seed,
                         change = config_diff(base_config, cfg))
  saveRDS(cfg, file.path("scenario_results", sprintf("config_%02d.rds", i)))
}
results <- do.call(rbind, results)
log     <- do.call(rbind, log)

write.csv(results, "scenario_results/power_by_scenario.csv", row.names = FALSE)
write.csv(log,     "scenario_results/scenario_log.csv",       row.names = FALSE)
writeLines(capture.output(sessionInfo()), "scenario_results/session_info.txt")

# Summary: minimum and mean power across the candidate true shapes
summary_tab <- aggregate(power ~ n_per_arm + max_effect, data = results,
                         FUN = function(x) c(min = min(x), mean = mean(x)))
print(summary_tab)

# Reproducibility check: rerun one scenario, results must match exactly
check <- run_scenario(patch_config(base_config, as.list(grid[1, , drop = FALSE])))
stopifnot(identical(check$power,
                    results$power[results$scenario == 1]))
cat("\nReproducibility check passed: scenario 1 rerun gives identical power.\n")
