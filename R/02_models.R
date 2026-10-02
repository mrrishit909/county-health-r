# Step 2: what goes with longer life, county by county.
#   Rscript R/02_models.R   -> results/ols.csv, vif.csv, fit.csv, mixed.csv, state_effects.csv, residuals.csv
# Predictors are standardised (z-scores), so each coefficient is "years of life expectancy per 1 SD".
# Errors are heteroskedasticity-robust (HC3). A mixed model then asks how much of the gap is between states.
suppressMessages({library(tidyverse); library(sandwich); library(lmtest); library(car); library(lme4)})

d <- read_csv("results/analysis_data.csv", show_col_types = FALSE) |>
  mutate(log_income = log(income), log_primary_care = log1p(primary_care * 1e5))      # doctors per 100,000
preds <- c("log_income", "some_college", "unemployment", "single_parent", "smoking", "obesity", "inactivity",
           "drinking", "uninsured", "log_primary_care", "pm25", "rural", "broadband", "age65", "black", "hispanic", "aian")
z <- d |> mutate(across(all_of(preds), ~ as.numeric(scale(.x))))
f <- reformulate(preds, "life_exp")

ols <- lm(f, data = z)
rob <- coeftest(ols, vcov = vcovHC(ols, type = "HC3"))
tibble(term = rownames(rob), estimate = rob[, 1], robust_se = rob[, 2], t = rob[, 3], p = rob[, 4]) |>
  write_csv("results/ols.csv")
tibble(term = names(vif(ols)), vif = unname(vif(ols))) |> write_csv("results/vif.csv")

null <- lmer(life_exp ~ 1 + (1 | state), data = z, REML = TRUE)
mixed <- lmer(update(f, . ~ . + (1 | state)), data = z, REML = TRUE)
vc <- function(m) as.data.frame(VarCorr(m))$vcov
icc <- function(m) vc(m)[1] / sum(vc(m))
tibble(model = c("state only", "state + county factors"),
       state_variance = c(vc(null)[1], vc(mixed)[1]), county_variance = c(vc(null)[2], vc(mixed)[2]),
       share_between_states = c(icc(null), icc(mixed))) |> write_csv("results/mixed.csv")
tibble(state = rownames(ranef(mixed)$state), effect = ranef(mixed)$state[, 1]) |> arrange(effect) |>
  write_csv("results/state_effects.csv")
tibble(term = names(fixef(mixed)), mixed_estimate = unname(fixef(mixed))) |> write_csv("results/mixed_fixed.csv")

tibble(n = nobs(ols), r2 = summary(ols)$r.squared, adj_r2 = summary(ols)$adj.r.squared,
       rmse_years = sqrt(mean(residuals(ols)^2)), mean_life_exp = mean(d$life_exp), sd_life_exp = sd(d$life_exp)) |>
  write_csv("results/fit.csv")
d |> transmute(fips, state, county, population, life_exp, predicted = fitted(ols), residual = residuals(ols)) |>
  write_csv("results/residuals.csv")

print(read_csv("results/fit.csv", show_col_types = FALSE))
print(read_csv("results/ols.csv", show_col_types = FALSE) |> arrange(desc(abs(estimate))), n = 20)
print(read_csv("results/vif.csv", show_col_types = FALSE) |> arrange(desc(vif)), n = 5)
print(read_csv("results/mixed.csv", show_col_types = FALSE))
