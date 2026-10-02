"""The project's check: the R results, recomputed in Python from the same analysis table.

    ./venv/bin/python check.py

1. The OLS coefficients and their HC3 robust standard errors (R: lm + sandwich) match statsmodels to 1e-6.
2. R-squared and RMSE match; residuals.csv is the OLS residual for every county.
3. Moran's I of the residuals, from R's neighbour list (results/neighbors.csv, row-standardised), matches to 1e-9.
4. The mixed model's fixed effects (R: lme4, REML) match statsmodels MixedLM to 1e-3 years.
"""
import numpy as np
import pandas as pd
import statsmodels.api as sm
import statsmodels.formula.api as smf

R = "results/"
PREDS = ["log_income", "some_college", "unemployment", "single_parent", "smoking", "obesity", "inactivity", "drinking",
         "uninsured", "log_primary_care", "pm25", "rural", "broadband", "age65", "black", "hispanic", "aian"]


def main():
    d = pd.read_csv(R + "analysis_data.csv", dtype={"fips": str})
    d["log_income"] = np.log(d["income"])
    d["log_primary_care"] = np.log1p(d["primary_care"] * 1e5)
    z = d.copy()
    for p in PREDS:
        z[p] = (d[p] - d[p].mean()) / d[p].std(ddof=1)                # R's scale(): sample SD
    X = sm.add_constant(z[PREDS])
    fit = sm.OLS(z["life_exp"], X).fit(cov_type="HC3")
    r = pd.read_csv(R + "ols.csv").set_index("term").rename(index={"(Intercept)": "const"})
    assert np.allclose(fit.params[r.index], r["estimate"], atol=1e-6), (fit.params - r["estimate"]).abs().max()
    assert np.allclose(fit.bse[r.index], r["robust_se"], atol=1e-6), (fit.bse - r["robust_se"]).abs().max()
    f = pd.read_csv(R + "fit.csv").iloc[0]
    assert abs(fit.rsquared - f["r2"]) < 1e-9 and abs(np.sqrt(np.mean(fit.resid ** 2)) - f["rmse_years"]) < 1e-9
    res = pd.read_csv(R + "residuals.csv", dtype={"fips": str}).set_index("fips")
    assert np.allclose(res.loc[d["fips"], "residual"].values, fit.resid.values, atol=1e-9)

    edges = pd.read_csv(R + "neighbors.csv", dtype=str)
    moran = pd.read_csv(R + "moran.csv").set_index("variable")
    nodes = sorted(set(edges["from"]))
    e = res.loc[nodes, "residual"]
    e = e - e.mean()
    deg = edges.groupby("from").size()
    w = 1.0 / deg.loc[edges["from"]].values                           # row-standardised weights
    num = (w * e.loc[edges["from"]].values * e.loc[edges["to"]].values).sum()
    n, s0 = len(nodes), w.sum()
    i = n / s0 * num / (e ** 2).sum()
    assert abs(i - moran.loc["model residual", "morans_i"]) < 1e-9, (i, moran.loc["model residual", "morans_i"])

    mixed = smf.mixedlm("life_exp ~ " + " + ".join(PREDS), z, groups=z["state"]).fit(reml=True)
    mf = pd.read_csv(R + "mixed_fixed.csv").set_index("term").rename(index={"(Intercept)": "Intercept"})["mixed_estimate"]
    gap = (mixed.fe_params[mf.index] - mf).abs().max()
    assert gap < 1e-3, gap
    print(f"OK: {len(PREDS)} OLS coefficients and HC3 SEs, R-squared {fit.rsquared:.3f}, all {len(d):,} residuals, "
          f"Moran's I {i:.4f} on {n:,} counties, and the mixed model's fixed effects (max gap {gap:.1e}) match R")


if __name__ == "__main__":
    main()
