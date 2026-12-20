## Every scored MPB run in one table: outputs/allForecastScores.csv (one row per run x suppression x scored area x
## forecast) and outputs/forecastScoreSummary.csv (mean over windows, by run x suppression x area x horizon).
## Runs scored before mpbRedTopSpread's suppressionScenarios (2026-12-18) used one pooled control share in
## forecast years when fitted on Kevan's data (Suppression "pooledShare") and none on the modules' data ("none").
library(data.table)
fs <- Sys.glob(file.path("outputs", "*", "forecastScores_*.csv"))
d <- rbindlist(lapply(fs, function(f) {
  x <- fread(f)
  run <- basename(dirname(f))
  if (!"Suppression" %in% names(x)) x[, Suppression := if (startsWith(run, "kevan_")) "pooledShare" else "none"]
  if (!"Forecaster" %in% names(x)) x[, Forecaster := "model"] # before the "same as last year" benchmark rows
  x[, `:=`(run = run,
           pineRemoval = !grepl("_noDepletion", basename(f)),
           forecastImmigrants = !grepl("_noImmigration", basename(f)),
           reachKm = if (grepl("_reach", run)) as.numeric(sub(".*_reach([0-9.]+)km.*", "\\1", run)) else 100,
           maxGrowthRate = if (grepl("_maxR", run)) as.numeric(sub(".*_maxR([0-9.]+).*", "\\1", run)) else Inf,
           studyArea = sub("_.*", "", run),
           version = regmatches(run, regexpr("v[0-9]+", run)),
           seed = as.integer(sub(".*_seed([0-9]+).*", "\\1", run)),
           covariates = grepl("_cov_", run),
           pineAge = fifelse(grepl("age80kevan", run), "Kevan age 80",
                             fifelse(grepl("age80", run), "SCANFI age 80", "all pine")))]
}), fill = TRUE)
setcolorder(d, c("studyArea", "version", "covariates", "pineAge", "seed", "reachKm", "maxGrowthRate", "pineRemoval", "forecastImmigrants", "Forecaster", "Suppression", "area"))
fwrite(d, file.path("outputs", "allForecastScores.csv"))

s <- d[, .(nWindows = .N,
           AUC = round(mean(AUC, na.rm = TRUE), 3),
           spearman = round(mean(spearman, na.rm = TRUE), 3),
           R2log1p = round(mean(R2log1p, na.rm = TRUE), 3),
           NSElog1p = round(mean(NSElog1p, na.rm = TRUE), 3),
           top1000Pct = round(mean(top1000Pct, na.rm = TRUE), 1),
           medianPredOverObs = signif(median(predTotal / obsTotal), 2),
           nZeroForecasts = sum(predTotal == 0)),
       by = .(studyArea, version, covariates, pineAge, seed, reachKm, maxGrowthRate, pineRemoval, forecastImmigrants, Forecaster, Suppression, area, ForecastHorizon)]
setorderv(s, c("studyArea", "version", "covariates", "pineAge", "seed", "reachKm", "maxGrowthRate", "area", "pineRemoval", "forecastImmigrants", "Forecaster", "Suppression", "ForecastHorizon"))
fwrite(s, file.path("outputs", "forecastScoreSummary.csv"))
print(s, nrows = 1000)
