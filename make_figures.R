# Poster figures, rebuilt from the saved results
# ------------------------------------------------------------------
# Reads only files written by the experiment scripts:
#   results/partB_llm_runs_wide.csv          (run_experiment.R)
#   results/variability_summary.csv          (run_variability.R)
#   scenario_results/power_by_scenario.csv   (mcpmod_scenarios.R)
# Writes PNGs (300 dpi, sized for the poster) to figures/.
# Also reads baseline/example_study.R (appendMCP example config) for the
# Background testing graph.
#
# Usage: set this repository as the working directory, then
#        source("make_figures.R")
# ------------------------------------------------------------------

library(ggplot2)   # installed with appendMCP

dir.create("figures", showWarnings = FALSE)
NAVY   <- "#1F3864"
ORANGE <- "#B84A0E"
GREY   <- "#4D4D4D"

poster_theme <- theme_classic(base_size = 20) +
  theme(panel.grid.major.y = element_line(colour = "#E0E0E0"),
        legend.title = element_blank(),
        plot.title = element_text(face = "bold"))

# ---------------- Background: graphical testing procedure ----------------
# Drawn from appendMCP's example config itself: hypotheses, initial weights w,
# transition matrix g and total one-sided alpha all come from the config.
env <- new.env()
sys.source("baseline/example_study.R", envir = env)
cfg   <- get("example_study_config", envir = env)
wts   <- cfg$graph$w
G     <- cfg$graph$g
alpha <- cfg$alpha

r   <- 0.55                                     # node radius
hyp <- data.frame(id = 1:3,
                  label = paste0("H", 1:3, ": ", cfg$hypotheses$endpoint),
                  type  = cfg$hypotheses$type,
                  x = c(-1.6, 1.6, 0), y = c(1, 1, -1.3),
                  stringsAsFactors = FALSE)
hyp$col  <- ifelse(hyp$type == "Primary", NAVY, ORANGE)
hyp$w    <- paste0("w = ", as.character(wts))
hyp$a    <- ifelse(wts == 0, "α = 0", sprintf("α = %.3f", wts * alpha))

th   <- seq(0, 2 * pi, length.out = 200)
circ <- do.call(rbind, lapply(hyp$id, function(i)
  data.frame(id = i, x = hyp$x[i] + r * cos(th), y = hyp$y[i] + r * sin(th))))

# One edge per non-zero entry of g, trimmed to the node edges
edges <- do.call(rbind, lapply(which(G > 0, arr.ind = FALSE), function(k) {
  i <- (k - 1) %% nrow(G) + 1; j <- (k - 1) %/% nrow(G) + 1
  dx <- hyp$x[j] - hyp$x[i]; dy <- hyp$y[j] - hyp$y[i]; len <- sqrt(dx^2 + dy^2)
  ux <- dx / len; uy <- dy / len
  gap <- r + 0.08
  data.frame(x = hyp$x[i] + gap * ux, y = hyp$y[i] + gap * uy,
             xend = hyp$x[j] - gap * ux, yend = hyp$y[j] - gap * uy,
             # label sits outside the curve (left of travel for a clockwise cycle)
             lx = (hyp$x[i] + hyp$x[j]) / 2 - uy * (0.18 * len + 0.12),
             ly = (hyp$y[i] + hyp$y[j]) / 2 + ux * (0.18 * len + 0.12),
             lab = as.character(G[i, j]))
}))

p0 <- ggplot() +
  geom_curve(data = edges, aes(x = x, y = y, xend = xend, yend = yend),
             curvature = -0.3, linewidth = 1.1, colour = "#1A1A1A",
             arrow = arrow(length = unit(0.35, "cm"), type = "closed")) +
  geom_text(data = edges, aes(lx, ly, label = lab), size = 6, fontface = "bold") +
  geom_polygon(data = circ, aes(x, y, group = id), fill = "white",
               colour = rep(hyp$col, each = length(th)), linewidth = 1.6) +
  geom_text(data = hyp, aes(x, y + 0.2, label = label), size = 6, fontface = "bold", colour = hyp$col) +
  geom_text(data = hyp, aes(x, y - 0.05, label = w), size = 5.5, fontface = "bold", colour = hyp$col) +
  geom_text(data = hyp, aes(x, y - 0.28, label = a), size = 4.2, colour = GREY) +
  geom_text(data = hyp, aes(x, ifelse(type == "Primary", y + r + 0.22, y - r - 0.22), label = type),
            size = 4.8, fontface = "italic", colour = GREY) +
  annotate("text", x = 0, y = 0.2, size = 4.8, colour = GREY,
           label = sprintf("Total one-sided α = %s", format(alpha))) +
  coord_equal(xlim = c(-2.6, 2.6), ylim = c(-2.25, 2.05), expand = FALSE) +
  theme_void()
ggsave("figures/background_testing_graph.png", p0, width = 8, height = 6.6, dpi = 300, bg = "white")

# ---------------- Results 1: "Set equal weights" -------------------------
# Request 3 split the agents: agents 1, 2, 4 used (1/3, 1/3, 1/3);
# agents 3 and 5 used (0.5, 0.5, 0). Agent 1 and agent 3 represent the two readings.
w <- read.csv("results/partB_llm_runs_wide.csv", stringsAsFactors = FALSE)
efs <- subset(w, request == 3 & table == "6a_power" & metric == "Power" & subset == "H3")
efs$analysis <- as.integer(efs$analysis)
r1 <- rbind(
  data.frame(analysis = efs$analysis, power = efs$value.1,
             reading = "Reading A: (1/3, 1/3, 1/3), 3 agents"),
  data.frame(analysis = efs$analysis, power = efs$value.3,
             reading = "Reading B: (0.5, 0.5, 0), 2 agents")
)
r1$label <- factor(ifelse(r1$analysis == max(r1$analysis), "Final",
                          paste("Analysis", r1$analysis)),
                   levels = c(paste("Analysis", 1:3), "Final"))

p1 <- ggplot(r1, aes(label, power, fill = reading)) +
  geom_col(position = position_dodge(width = 0.75), width = 0.7) +
  geom_text(aes(label = sprintf("%.0f%%", 100 * power)),
            position = position_dodge(width = 0.75), vjust = -0.4, size = 6) +
  scale_fill_manual(values = c(NAVY, ORANGE)) +
  scale_y_continuous(labels = function(x) paste0(100 * x, "%"),
                     limits = c(0, 1.05), breaks = seq(0, 1, 0.2)) +
  labs(x = NULL, y = "EFS (H3) power, cumulative",
       title = "“Set equal weights”: EFS power by analysis") +
  guides(fill = guide_legend(nrow = 2)) +
  poster_theme +
  theme(legend.position = "bottom")
ggsave("figures/results1_equal_weights.png", p1, width = 10.5, height = 7.2, dpi = 300, bg = "white")

# ---------------- Results 2: Monte Carlo variability ---------------------
# Observed run-to-run SD of final-analysis power (bars) vs the Monte Carlo SE
# sqrt(p_hat (1 - p_hat) / B) (diamonds), by CR sample size and B.
v <- read.csv("results/variability_summary.csv", stringsAsFactors = FALSE)
fin <- subset(v, table == "6a_power" & analysis == "4" & metric == "Power")
fin$hyp <- factor(fin$subset, levels = c("H1", "H2", "H3"),
                  labels = c("CR (H1)", "OS (H2)", "EFS (H3)"))
fin$B     <- factor(fin$sims, levels = c(1000, 10000))   # fixed: no format()/NA labels
fin$n_lab <- factor(fin$cr_sample_size)

p2 <- ggplot(fin, aes(n_lab, 100 * sd, fill = B)) +
  geom_col(position = position_dodge(width = 0.8), width = 0.75) +
  geom_point(aes(y = 100 * expected_mc_se, group = B, shape = "se"),
             position = position_dodge(width = 0.8), size = 4, colour = "black",
             show.legend = c(fill = FALSE, shape = TRUE)) +
  facet_wrap(~ hyp) +
  scale_fill_manual(values = c("1000" = ORANGE, "10000" = NAVY),
                    labels = c(expression(paste("Observed SD, ", italic(B), " = 1,000")),
                               expression(paste("Observed SD, ", italic(B), " = 10,000")))) +
  scale_shape_manual(values = c(se = 18),
                     labels = expression(paste("Monte Carlo SE, ",
                                               sqrt(hat(p) * (1 - hat(p)) / italic(B))))) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.05))) +
  labs(x = "CR sample size", y = "Run-to-run SD of final power\n(percentage points)") +
  guides(fill = guide_legend(order = 1, nrow = 2), shape = guide_legend(order = 2)) +
  poster_theme +
  theme(legend.position = "bottom",
        legend.text = element_text(size = 15),
        strip.background = element_blank(),
        strip.text = element_text(face = "bold", size = 20))
ggsave("figures/results2_variability.png", p2, width = 10.5, height = 7.0, dpi = 300, bg = "white")

# ---------------- Results 3: MCPMod prototype ----------------------------
# MCP-step power by patients per arm; minimum and mean across the candidate
# true dose-response shapes. Works for any n_per_arm grid (incl. 70/arm).
s <- read.csv("scenario_results/power_by_scenario.csv", stringsAsFactors = FALSE)
summ <- rbind(
  transform(aggregate(power ~ n_per_arm + max_effect, data = s, FUN = min),  stat = "minimum"),
  transform(aggregate(power ~ n_per_arm + max_effect, data = s, FUN = mean), stat = "mean")
)
summ$effect <- factor(sprintf("Max effect %.2f", summ$max_effect),
                      levels = c("Max effect 0.15", "Max effect 0.10"))
summ$stat <- factor(summ$stat, levels = c("minimum", "mean"),
                    labels = c("minimum across shapes", "mean across shapes"))
summ$series <- factor(paste0(summ$effect, ": ", summ$stat),
                      levels = c("Max effect 0.15: minimum across shapes",
                                 "Max effect 0.15: mean across shapes",
                                 "Max effect 0.10: minimum across shapes",
                                 "Max effect 0.10: mean across shapes"))
mins <- subset(summ, stat == "minimum across shapes")

p3 <- ggplot(summ, aes(n_per_arm, 100 * power, group = series)) +
  geom_hline(yintercept = 80, linetype = "dotted", colour = GREY, linewidth = 0.8) +
  annotate("text", x = 31, y = 82, label = "80% power", hjust = 0, colour = GREY, size = 6) +
  geom_line(aes(colour = series, linetype = series), linewidth = 1.4) +
  geom_point(aes(colour = series, fill = series), shape = 21, size = 4, stroke = 1.5) +
  geom_text(data = mins, aes(label = sprintf("%.0f%%", 100 * power), colour = series),
            vjust = 2.2, size = 5.5, fontface = "bold", show.legend = FALSE) +
  scale_colour_manual(values = c(NAVY, NAVY, ORANGE, ORANGE)) +
  scale_linetype_manual(values = c("solid", "dashed", "solid", "dashed")) +
  scale_fill_manual(values = c(NAVY, "white", ORANGE, "white")) +
  scale_x_continuous(breaks = sort(unique(summ$n_per_arm)), limits = c(22, 128)) +
  scale_y_continuous(limits = c(20, 100), breaks = seq(20, 100, 10)) +
  labs(x = "Patients per dose arm (5 arms)", y = "MCP-step power (%)") +
  poster_theme +
  theme(legend.position = c(0.98, 0.02),
        legend.justification = c(1, 0),
        legend.key.width = unit(1.6, "cm"),
        legend.text = element_text(size = 14))
ggsave("figures/results3_mcpmod_power.png", p3, width = 10.5, height = 7.0, dpi = 300, bg = "white")

cat("Saved 4 figures to figures/\n")
