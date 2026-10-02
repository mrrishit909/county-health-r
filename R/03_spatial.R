# Step 3: does what the model misses cluster on the map?
#   Rscript R/03_spatial.R   -> results/moran.csv, lisa.csv, neighbors.csv, charts/03_residual_map.png
# Counties sharing a border or a corner are neighbours (queen contiguity, 2024 Census cartographic boundaries).
# Moran's I tests whether residuals look like their neighbours'; local Moran (LISA) finds where.
suppressMessages({library(tidyverse); library(sf); library(spdep); library(tigris)})
options(tigris_use_cache = TRUE)

res <- read_csv("results/residuals.csv", show_col_types = FALSE, col_types = cols(fips = "c"))
shapes <- counties(cb = TRUE, resolution = "20m", year = 2024, progress_bar = FALSE) |>
  select(fips = GEOID) |> inner_join(res, by = "fips")
nb <- poly2nb(shapes, queen = TRUE)
islands <- which(card(nb) == 0)                                  # Hawaii, islands: no land neighbours
shp <- if (length(islands)) shapes[-islands, ] else shapes
nb <- poly2nb(shp, queen = TRUE)
w <- nb2listw(nb, style = "W", zero.policy = TRUE)

mt <- moran.test(shp$residual, w, zero.policy = TRUE)
mo <- moran.test(shp$life_exp, w, zero.policy = TRUE)
tibble(variable = c("life expectancy", "model residual"),
       morans_i = c(mo$estimate[["Moran I statistic"]], mt$estimate[["Moran I statistic"]]),
       p = c(mo$p.value, mt$p.value), counties = nrow(shp), dropped_islands = length(islands)) |>
  write_csv("results/moran.csv")

edges <- map2_dfr(seq_along(nb), nb, ~ if (.y[1] == 0) NULL else tibble(from = shp$fips[.x], to = shp$fips[.y]))
write_csv(edges, "results/neighbors.csv")

lm_local <- localmoran(shp$residual, w, zero.policy = TRUE)
lag <- lag.listw(w, shp$residual, zero.policy = TRUE)
shp <- shp |> mutate(local_i = lm_local[, "Ii"], p_local = lm_local[, "Pr(z != E(Ii))"],
                     cluster = case_when(p_local >= 0.05 ~ "not significant",
                                         residual < 0 & lag < 0 ~ "shorter than predicted, so are neighbours",
                                         residual > 0 & lag > 0 ~ "longer than predicted, so are neighbours",
                                         TRUE ~ "differs from neighbours"))
lisa <- shp |> st_drop_geometry() |> select(fips, state, county, population, life_exp, predicted, residual, local_i, p_local, cluster)
write_csv(lisa, "results/lisa.csv")

lower48 <- shp |> filter(!state %in% c("AK", "HI"))
p <- ggplot(lower48) +
  geom_sf(aes(fill = cluster), colour = NA) +
  scale_fill_manual(values = c("shorter than predicted, so are neighbours" = "#d95926",
                               "longer than predicted, so are neighbours" = "#3987e5",
                               "differs from neighbours" = "#9a9a96", "not significant" = "#242424"), name = NULL) +
  coord_sf(crs = 5070) + theme_void(base_size = 11) +
  theme(plot.background = element_rect(fill = "#0b0b0b", colour = NA), text = element_text(colour = "#f2f2f0"),
        legend.position = "bottom", plot.title = element_text(size = 13)) +
  guides(fill = guide_legend(nrow = 2)) +
  labs(title = "Where life expectancy differs from what county factors predict, in clusters (local Moran, p < 0.05)")
ggsave("charts/03_residual_map.png", p, width = 10, height = 6.4, dpi = 150)

print(read_csv("results/moran.csv", show_col_types = FALSE))
print(count(lisa, cluster))
print(lisa |> filter(cluster == "shorter than predicted, so are neighbours") |> count(state, sort = TRUE) |> head(10))
