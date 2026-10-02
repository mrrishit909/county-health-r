# Step 4: charts.   Rscript R/04_charts.R   -> charts/01_coefficients.png, 02_states.png, 04_observed_predicted.png
suppressMessages({library(tidyverse); library(scales)})
theme_set(theme_minimal(base_size = 11) +
  theme(plot.background = element_rect(fill = "#0b0b0b", colour = NA), panel.background = element_rect(fill = "#0b0b0b", colour = NA),
        panel.grid = element_line(colour = "#1d1d1d"), text = element_text(colour = "#f2f2f0"),
        axis.text = element_text(colour = "#8a8a87"), plot.title = element_text(size = 13), plot.title.position = "plot"))
label <- c(log_income = "Median household income (log)", some_college = "Some college", unemployment = "Unemployment",
           single_parent = "Children in single-parent homes", smoking = "Adult smoking", obesity = "Adult obesity",
           inactivity = "Physical inactivity", drinking = "Excessive drinking", uninsured = "Uninsured",
           log_primary_care = "Primary care doctors (log)", pm25 = "Fine particle pollution", rural = "Rural share",
           broadband = "Broadband access", age65 = "Aged 65+", black = "Non-Hispanic Black", hispanic = "Hispanic",
           aian = "American Indian / Alaska Native")

ols <- read_csv("results/ols.csv", show_col_types = FALSE) |> filter(term != "(Intercept)") |>
  mutate(name = fct_reorder(label[term], estimate), lo = estimate - 1.96 * robust_se, hi = estimate + 1.96 * robust_se,
         sig = if_else(p < 0.05, "p < 0.05", "not significant"))
p1 <- ggplot(ols, aes(estimate, name, colour = sig)) +
  geom_vline(xintercept = 0, colour = "#8a8a87", linetype = 2) +
  geom_errorbarh(aes(xmin = lo, xmax = hi), height = 0) + geom_point(size = 2.4) +
  scale_colour_manual(values = c("p < 0.05" = "#3987e5", "not significant" = "#6a6a68"), name = NULL) +
  labs(x = "years of life expectancy per 1 standard deviation (95% CI, robust)", y = NULL,
       title = "What goes with longer lives across 2,992 US counties, all factors together") +
  theme(legend.position = "bottom")
ggsave("charts/01_coefficients.png", p1, width = 10, height = 6, dpi = 150)

st <- read_csv("results/state_effects.csv", show_col_types = FALSE) |> mutate(state = fct_reorder(state, effect))
p2 <- ggplot(st, aes(effect, state, fill = effect > 0)) + geom_col(width = 0.75) +
  scale_fill_manual(values = c("TRUE" = "#3987e5", "FALSE" = "#d95926"), guide = "none") +
  labs(x = "years above or below what the county factors predict (state random effect)", y = NULL,
       title = "After county factors, the state still matters: each state's shift in life expectancy") +
  theme(axis.text.y = element_text(size = 7))
ggsave("charts/02_states.png", p2, width = 10, height = 8, dpi = 150)

r <- read_csv("results/residuals.csv", show_col_types = FALSE)
big <- r |> filter(population >= 100000)
lab_df <- bind_rows(slice_max(big, residual, n = 4), slice_min(big, residual, n = 4)) |>
  mutate(lab = paste0(county, ", ", state))
p4 <- ggplot(r, aes(predicted, life_exp)) +
  geom_abline(colour = "#8a8a87", linetype = 2) + geom_point(alpha = 0.35, size = 0.9, colour = "#9a9a96") +
  geom_point(data = lab_df, colour = "#d95926", size = 2) +
  geom_text(data = lab_df, aes(label = lab), colour = "#f2f2f0", size = 3, hjust = -0.08, vjust = 0.4, check_overlap = TRUE) +
  labs(x = "predicted life expectancy (years)", y = "actual life expectancy (years)",
       title = "Counties of 100,000+ people that beat or miss their prediction the most")
ggsave("charts/04_observed_predicted.png", p4, width = 10, height = 6, dpi = 150)
big |> arrange(desc(residual)) |> slice(c(1:10, (n() - 9):n())) |> write_csv("results/biggest_gaps.csv")
cat("charts written\n")
