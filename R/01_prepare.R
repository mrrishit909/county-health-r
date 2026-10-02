# Step 1: County Health Rankings 2025 -> one tidy county table for modelling.
#   Rscript R/01_prepare.R   -> results/analysis_data.csv, results/missing.csv
# The CSV has two header rows (labels, then codes) and state and national rows mixed with county rows.
suppressMessages(library(tidyverse))

raw <- read_csv("data/raw/analytic_data2025_v3.csv", skip = 1, show_col_types = FALSE, guess_max = 5000)

vars <- c(life_exp = "v147", income = "v063", some_college = "v069", unemployment = "v023",
          single_parent = "v082", smoking = "v009", obesity = "v011", inactivity = "v070", drinking = "v049",
          uninsured = "v085", primary_care = "v004", pm25 = "v125", rural = "v058", broadband = "v166",
          age65 = "v053", black = "v054", hispanic = "v056", aian = "v055", population = "v051")

counties <- raw |>
  filter(countycode != "000") |>                                   # drop state and national summary rows
  select(fips = fipscode, state, county, all_of(setNames(paste0(vars, "_rawvalue"), names(vars))), pc_doctors = v004_numerator) |>
  mutate(across(life_exp:pc_doctors, as.numeric),
         # a blank physician rate with a zero numerator is a county with no primary care physicians, not missing data
         primary_care = if_else(is.na(primary_care) & pc_doctors %in% 0, 0, primary_care)) |>
  select(-pc_doctors)

missing <- counties |>
  summarise(across(life_exp:aian, ~ sum(is.na(.x)))) |>
  pivot_longer(everything(), names_to = "variable", values_to = "counties_missing") |>
  arrange(desc(counties_missing))
write_csv(missing, "results/missing.csv")

analysis <- counties |>
  drop_na(life_exp:aian) |>
  mutate(log_income = log(income), log_primary_care = log1p(primary_care))
write_csv(analysis, "results/analysis_data.csv")

cat(nrow(counties), "counties;", nrow(analysis), "with every variable;",
    nrow(counties) - nrow(analysis), "dropped\n")
print(missing |> filter(counties_missing > 0))
