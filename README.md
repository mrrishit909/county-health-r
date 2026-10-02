# What goes with longer lives in US counties (R)

County life expectancy in the US runs from 54 to 94 years; even the middle 98% of counties span 17 years (65.8 to 83.0). This R project asks which county conditions go
with that gap, how much of it is about the state a county is in, and where the gap is bigger or smaller than those
conditions predict.

Build log: https://mrrishit909.github.io/projects/county-health-r/ · Report: `docs/report.html`

## Data

County Health Rankings & Roadmaps, 2025 analytic data (v3, University of Wisconsin Population Health Institute):
3,152 counties and 90 measures. Census 2024 cartographic county boundaries come via `tigris`.
`data/raw` is not committed; `results/analysis_data.csv` is the modelling table.

The file has two header rows (labels, then codes) and state rows mixed in with county rows. Two decisions:
- **Zero doctors is not missing.** A blank primary-care rate with a zero numerator means a county with no primary care
  physicians. It is coded 0 rather than dropped, which keeps 141 counties.
- **What is still dropped.** 160 counties still lack a variable: mostly very small counties where life expectancy is
  suppressed, and Alaska and Connecticut's new planning regions for air pollution (`results/missing.csv`).

## Steps

| Step | File | What it does |
|---|---|---|
| 1 | `R/01_prepare.R` | tidy county table (tidyverse) |
| 2 | `R/02_models.R` | OLS on 17 standardised factors with HC3 robust errors and VIF; state random-intercept model (lme4) |
| 3 | `R/03_spatial.R` | Moran's I of residuals and local clusters (sf, spdep, tigris) |
| 4 | `R/04_charts.R`, `report.Rmd` | charts (ggplot2) and a self-contained R Markdown report |
| 5 | `check.py` | everything re-fitted in Python to confirm the R results |

Run: `Rscript R/01_prepare.R && Rscript R/02_models.R && Rscript R/03_spatial.R && Rscript R/04_charts.R`, then
`Rscript -e 'rmarkdown::render("report.Rmd", output_dir = "docs")'` and `./venv/bin/python check.py`.

## Results

**Fit.** The 17 factors explain 72.2% of the variation in county life expectancy (mean 75.1 years, SD 3.6); the typical
miss is 1.9 years.

![coefficients](charts/01_coefficients.png)

Effects are in years per standard deviation, holding the others fixed:

| Factor | Years per SD |
|---|---|
| Median household income (log) | +1.24 |
| Adult smoking | −0.68 |
| Excessive drinking | +0.63 |
| American Indian / Alaska Native share | −0.58 |
| Aged 65+ | +0.46 |
| Children in single-parent homes | −0.44 |
| Hispanic share | +0.41 |
| Some college | +0.38 |

Physical inactivity, primary care, air pollution and the Black population share are not significant once the others
are in. Inactivity also overlaps heavily with smoking and obesity (VIF 9.8).

These are associations between counties, not effects on people. "Excessive drinking" is positive because binge
drinking is reported more in wealthier counties. Smoking, obesity and inactivity are themselves modelled estimates.

**The state.** States alone hold 39.5% of the variation. The county factors explain most of that: the between-state
variance falls from 5.36 to 1.10. But a state shift remains, from +1.9 years (Minnesota) to −2.1 years (Texas) relative
to what the county factors predict.

![states](charts/02_states.png)

**On the map.** What the model misses is not random. The residuals cluster (Moran's I 0.196; life expectancy itself
0.547). 139 counties form clusters where people die younger than predicted, notably in Texas, Tennessee, Virginia and
West Virginia. 162 counties form clusters where they live longer, in South Florida, the upper Midwest and the
Colorado/Utah mountains.

![map](charts/03_residual_map.png)

**College towns beat the model.** Among counties of 100,000+, the biggest over-performers are Brazos (Texas A&M),
Centre (Penn State), Collier, the Bronx, Clarke (University of Georgia), Cache (Utah State) and Champaign. In college
towns, low student household incomes understate how young and healthy the population is.

## The check

`check.py` re-fits the same models in Python from `results/analysis_data.csv`, and matches R on:
- all 17 coefficients and HC3 standard errors;
- R² and every residual;
- Moran's I from R's own neighbour list, to 1e-9;
- the mixed model's fixed effects (largest gap 8.7e-7 years).

## Not done

- No causal claims: this is cross-sectional and ecological.
- No spatial regression model (spatial lag or error); the clusters show one would fit better.
- Life expectancy is County Health Rankings' multi-year estimate; very small counties are suppressed and so left out.
