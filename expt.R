## Runs combinations of global.R's settings, one tmux pane per run. Each pane sources global.R with its
## row of the queue (the queue's columns are global.R's defaultDots). Run inside tmux, from this folder:
##   Rscript expt.R
## The queue, mpb_queue.rds, is resumed if it exists (its DONE rows are not rerun); delete it to start over.

## status: "SKIP" keeps a row from running; NA runs it (and clears an earlier SKIP)
Require::Install("PredictiveEcology/SpaDES.project@paneTitleStatus (>= 1.2.0.9052)") # SpaDES.project#249 and #251 (status in pane title); @development once merged

## install the packages once, here, so the workers only read the library
outs <- SpaDES.project::preRunSetupProject(file = "global.R", upTo = "params")

## Earlier runs: B, C (2026-12-08/09); B2, B3, B4 (2026-12-10); D at 250 m, then 500 m (2026-12-11, old code, stopped).
## Their queues are archived as mpb_queue_<date>_<runs>.rds.
## 2026-12-11 "v2": the new optimizer (log10 mean distance, up to 1000 generations with clusters' early stop,
## 100 km cap), fitted NB dispersion, C++ distances. B6-B10 differ only in the kernel / host; D is B6's model on
## the ecoregions.
v2 <- function(...) data.frame(.studyAreaType = "kevan", .res = 500, .likelihoodCells = "allPine",
                               .growth = "Boone2011fit", .omit2008 = TRUE, .fitNBsize = TRUE, .hostDepletion = "stems",
                               .kernel = "Weibull3", .runSuffix = "_v2", .concurrentFits = 4, status = NA, ...)
## v2 (B6-B10, D) stopped after each core group's first window: its second could not start workers on kodama,
## whose disk is full. Its queue is archived as mpb_queue_2026-12-12_v2.rds.
## 2026-12-12 "v3": booneShift's upper bound 2 -> 4 (fits sat on 2). B11 adds a share of dispersers that land at
## random over the pine cells (p_background, 0 to 1: whether, and how much); B6v3 is its nested model. Both on v2's
## four one-year windows, for a direct comparison.
v3 <- function(...) {
  d <- v2(...)
  d$.runSuffix <- "_v3"
  d$.windowsToFit <- I(list(c("X2009_X2010", "X2010_X2011", "X2011_X2012", "X2012_X2013")))
  d
}
## v3 finished (B6v3, B11); its queue is archived as mpb_queue_2026-12-12_v3.rds.
## 2026-12-12 "v4": the objective no longer replaces an attacked cell's -Inf log-likelihood with the lowest finite
## one (that let D's fits predict 0 for almost every attacked cell); a fit that gives an attacked cell no beetles
## is refused. Each window also reports in-sample AUC and R2 (outputs/<run>/mpbRedTopSpread/fitMetrics).
## D is refitted on all pine cells, with and without the background, on the six windows v2 fitted.
v4 <- function(...) {
  d <- v3(...)
  d$.runSuffix <- "_v4"
  d
}
dWindows <- I(list(c("X2005_X2006", "X2006_X2007", "X2007_X2008", "X2008_X2009", "X2009_X2010", "X2010_X2011")))
## v4 ran B6v4, B11v4 (done) and Dv4 (B6v4's model on the ecoregions); D11v4 was stopped: "background" was a share
## of the internal dispersers, spread evenly, so it could neither bring beetles in nor tell immigration from
## long-distance spread inside the study area. Its queue is mpb_queue.rds until Dv4 finishes.
## 2026-12-12 "v5": three sources. Local and long-distance dispersal from inside the study area (mixWeibull: short,
## no wind + long, with wind, its CV now at most 2) and immigrants from outside it (a number of trees, declining
## exponentially eastward from the west edge; 0 is none). Nested on v4's base (B6v4, Dv4):
##   base -> + immigrants (Weibull3) -> + immigrants + long kernel (mixWeibull)
v5 <- function(...) {
  d <- v4(...)
  d$.runSuffix <- "_v5"
  d
}
v5D <- function(...) transform(v5(...), .studyAreaType = "ecoregions", .concurrentFits = 6, .windowsToFit = dWindows)
## v5's kevan fits stopped short of their nested models' optima (B6v4 and B12 worse than B6v3), so its
## likelihood-ratio tests were not valid. Its queue is archived as mpb_queue_2026-12-13_v5.rds once D12/D13 finish.
## 2026-12-13 "v6": each model's population starts from the best fits of the models it nests (seedFits), so it
## cannot end worse than them; two random seeds per model. kevan only; D follows when D12/D13 finish.
seedRuns <- c(B6v3 = "kevan_500_allPine_Boone2011fit_nbSize_v3_someWindows",
              B6v4 = "kevan_500_allPine_Boone2011fit_nbSize_v4_someWindows",
              B12 = "kevan_500_allPine_Boone2011fit_nbSize_immigration_v5_someWindows",
              B13 = "kevan_500_allPine_Boone2011fit_mixWeibull_nbSize_immigration_v5_someWindows")
v6 <- function(seeds, fitSeed, ...) {
  d <- v4(...)
  d$.runSuffix <- "_v6"
  d$.seedFits <- I(list(unname(seedRuns[seeds])))
  d$.fitSeed <- fitSeed
  d
}
df6 <- do.call(rbind, lapply(1:2, function(s) rbind(
  v6(c("B6v3", "B6v4"), s, .immigration = FALSE),                                                 # B6v6
  v6(c("B6v3", "B6v4", "B12"), s, .immigration = TRUE),                                           # B12v6
  transform(v6(c("B6v3", "B6v4", "B12", "B13"), s, .immigration = TRUE), .kernel = "mixWeibull")  # B13v6
)))
## v6 finished: B6 and B12 agreed across the two seeds, B13 did not (2010-11: 9244.8 vs 9268.0; 2012-13: 15716.8
## vs 15692.0). Its queue is archived as mpb_queue_2026-12-13_v6.rds.
## 2026-12-14 "v7": B13 again with 60 workers per fit, so NP = 60 (was 30), from every earlier kevan fit's best,
## two seeds. Two windows at a time per run, to leave cores for other jobs.
v6Runs <- unlist(lapply(1:2, function(s) paste0("kevan_500_allPine_Boone2011fit_", c("nbSize", "nbSize_immigration",
  "mixWeibull_nbSize_immigration"), "_seed", s, "_v6_someWindows")))
df7 <- do.call(rbind, lapply(1:2, function(s) {
  d <- transform(v6(c("B6v3", "B6v4", "B12", "B13"), s, .immigration = TRUE), .kernel = "mixWeibull")
  d$.seedFits <- I(list(c(unname(seedRuns), v6Runs)))
  d$.runSuffix <- "_v7"
  d$.nCoresNeeded <- 60
  d$.concurrentFits <- 2
  d
}))
## "v8" (to launch when D12/D13 finish): D12 and D13 again with 30 workers per fit (NP 30; 60 until 2026-12-15), two seeds, each from
## the best of Dv4 (where it has a fit), D12v5 and D13v5. Two windows at a time per run.
dSeedRuns <- c(Dv4 = "ecoregions_500_allPine_Boone2011fit_nbSize_v4_someWindows",
               D12 = "ecoregions_500_allPine_Boone2011fit_nbSize_immigration_v5_someWindows",
               D13 = "ecoregions_500_allPine_Boone2011fit_mixWeibull_nbSize_immigration_v5_someWindows")
v8D <- function(seeds, fitSeed, ...) {
  d <- v5D(...)
  d$.runSuffix <- "_v8"
  d$.seedFits <- I(list(unname(dSeedRuns[seeds])))
  d$.fitSeed <- fitSeed
  d$.nCoresNeeded <- 30 # 2026-12-15: was 60 (Eliot)
  d$.concurrentFits <- 2
  d
}
## 2026-12-15: D14 = D13 + cold_tolerance + smi (BioSIM, via mpbClimateData; fixed rescaling as on kevan).
## clusters' convergence rule (as fireSense_spreadFit's: window 300, at least 350 generations). 30 workers
## per fit, two fits at a time per run: 6 runs x 2 x 30 = 360 of the cluster's ~700 cores.
df8 <- do.call(rbind, lapply(1:2, function(s) {
  d12 <- v8D(c("Dv4", "D12"), s, .immigration = TRUE)
  d13 <- transform(v8D(c("Dv4", "D12", "D13"), s, .immigration = TRUE), .kernel = "mixWeibull")
  d14 <- d13
  d12$.growthCovariates <- d13$.growthCovariates <- I(list(NA_character_))
  d14$.growthCovariates <- I(list(c("cold_tolerance", "smi")))
  rbind(d14, d12, d13)   # D14 first: its first run builds the BioSIM covariates (~1.5 h, then cached)
}))
## 2026-12-14 "v9" (kevan): the mixWeibull long CV cap back to 30 (it was 2; B10, without immigrants, sat at 30
## and beat B13 by 18-51), and growth covariates. B13c = B13 with the cap at 30; B14 = B13c + cold_tolerance + smi
## on log growth. 60 workers per fit, two seeds, from the best of B10 (v2), B12v6 and the B13 v6/v7 fits.
b13Seeds <- c("kevan_500_allPine_Boone2011fit_mixWeibull_nbSize_v2",
              unlist(lapply(1:2, function(s) c(
                paste0("kevan_500_allPine_Boone2011fit_nbSize_immigration_seed", s, "_v6_someWindows"),
                paste0("kevan_500_allPine_Boone2011fit_mixWeibull_nbSize_immigration_seed", s, "_v6_someWindows"),
                paste0("kevan_500_allPine_Boone2011fit_mixWeibull_nbSize_immigration_seed", s, "_NP60_v7_someWindows")))))
v9 <- function(fitSeed, ...) {
  d <- transform(v4(.immigration = TRUE, ...), .kernel = "mixWeibull")
  d$.runSuffix <- "_v9"
  d$.seedFits <- I(list(b13Seeds))
  d$.fitSeed <- fitSeed
  d$.nCoresNeeded <- 60
  d$.concurrentFits <- 2
  d
}
df9 <- do.call(rbind, lapply(1:2, function(s) {
  b14 <- v9(s); b14$.growthCovariates <- I(list(c("cold_tolerance", "smi")))
  b13c <- v9(s); b13c$.growthCovariates <- I(list(NA_character_))
  rbind(b13c, b14)   # B13c, B14
}))
## 2026-12-15 "v10" (kevan): does the emulator start (spreadEmulator, as fireSense_spreadFit's) save DEoptim
## generations? B13c (v9's model, no covariates), unseeded, NP 60, seed 1: a random start vs the emulator's.
v10 <- function(method) {
  d <- v9(1L)
  d$.runSuffix <- "_v10"
  d$.seedFits <- I(list(NA_character_))
  d$.initialPopMethod <- method
  d$.concurrentFits <- 1 # 60 workers per run while v9 runs
  d
}
df10 <- rbind(v10("random"), v10("emulator"))
## 2026-12-16 "pine" (D): which pine map forecasts better? D14v8 seed 1 (provincial AB/SK inventories, all pine)
## against SCANFI 2005 pine cover, each with and without pine in stands under 80 years (SCANFI 2005 age). Same
## model, seeds and settings as D14v8; only mpbPine's input changes. D14v8 seed 1 is the fourth fit.
## NB the allPine likelihood scores each map's own pine cells, so the four are compared on forecasts over
## common cells, not on their fit objectives.
dfPine <- do.call(rbind, lapply(list(c("provincial", 80), c("SCANFI", 0), c("SCANFI", 80)), function(x) {
  d <- df8[1, ]   # D14, seed 1
  d$.pineSource <- x[1]
  d$.pineMinAge <- as.numeric(x[2])
  d
}))
## 2026-12-16 "B" (kevanBuffer25: Kevan's grid plus 25 km per side, on the modules' data): A's v9 models
## (B13c, B14 = B13c + cold_tolerance + smi from BioSIM) on A's four windows, so A vs B shows the buffer's effect.
## Random start (v10: as good as seeded or emulator), two seeds, 30 workers per fit, two windows at a time.
vB <- function(fitSeed, covariates, suffix = "_v11") {
  d <- transform(v4(.immigration = TRUE), .kernel = "mixWeibull", .studyAreaType = "kevanBuffer25")
  d$.runSuffix <- suffix
  d$.fitSeed <- fitSeed
  d$.nCoresNeeded <- 30
  d$.concurrentFits <- 2
  d$.growthCovariates <- I(list(covariates))
  d
}
dfB <- do.call(rbind, lapply(1:2, function(s) rbind(vB(s, c("cold_tolerance", "smi")), vB(s, NA_character_))))
dfBscore <- transform(dfB, .validateOnly = TRUE) # 2026-12-17: forecasts and scores (Kevan area, whole B) from the saved B fits
## 2026-12-17: v11 was NOT buffered: LandR_MPB_studyArea's cached init gave B A's 100 x 100 grid (its inputs did not
## declare rasterToMatch; fixed in LandR_MPB_studyArea#4). v11 = A's area on the modules' data. v13 = the real B, 200 x 200.
dfB13 <- do.call(rbind, lapply(1:2, function(s) rbind(vB(s, c("cold_tolerance", "smi"), "_v13"), vB(s, NA_character_, "_v13"))))
## 2026-12-16 "v12" (A, final tests before all 55 windows): B14 (mixWeibull + immigrants + cold_tolerance + smi)
## with the fixed covariate scaling (v9's B14 predates it), and the same with no pine in stands under 80 years
## (SCANFI 2010 age). The 2008-09 windows are back in (immigration now models BC's beetles). Random start, one seed,
## 30 workers, the convergence rule (fireSense_spreadFit's).
v12 <- function(pineMinAge, pineAgeSource = "SCANFI") {
  d <- transform(v4(.immigration = TRUE), .kernel = "mixWeibull", .omit2008 = FALSE)
  d$.runSuffix <- "_v12"
  d$.windowsToFit <- I(list(c("X2008_X2009", "X2009_X2010", "X2010_X2011", "X2011_X2012", "X2012_X2013")))
  d$.growthCovariates <- I(list(c("cold_tolerance", "smi")))
  d$.fitSeed <- 1
  d$.nCoresNeeded <- 30
  d$.concurrentFits <- 3
  d$.pineMinAge <- pineMinAge
  d$.pineAgeSource <- pineAgeSource
  d
}
df12 <- rbind(v12(0), v12(80))
df12k <- v12(80, "kevan") # 2026-12-16: the same with the age from Kevan's data
## 2026-12-18: forecasts and scores of the three A v12 fits again, with and without simulated suppression
## (mpbRedTopSpread suppressionScenarios)
df12score <- transform(rbind(df12, df12k), .validateOnly = TRUE)
## 2026-12-18: the same forecasts with no pine removed (a test of how much the host calibration costs; not a fix)
df12noDepl <- transform(df12score, .forecastHostDepletion = FALSE)
## 2026-12-18 "nb3" (A): v12 (all pine, cold_tolerance + smi) with Boone's per-capita growth rate set by the 3 x 3
## mean dispersers (growthNeighbourhood = 3), not the cell's own: in Kevan's data next year's attacks rise with the
## neighbourhood at the same attacks in a cell, and isolated cells do not die out as Boone's Allee effect has it.
df13nb <- transform(v12(0), .growthNeighbourhood = 3L, .runSuffix = "_v13")
df12saly <- df12score[1, ] # 2026-12-18: A v12 all pine rescored, now with the "same as last year" benchmark rows
## 2026-12-19: A v12 all pine plus the 2007-08 window, so a window is scored on 2009 (the immigration pulse: 57% of
## 2009's attacked trees were > 2 km from any 2008 attack; every other year 0-5%). Same-as-last-year scores 0.51 there.
## The other five windows' fits are reused (windowsToFit is not in a fit's Cache key).
df12w07 <- v12(0)
df12w07$.windowsToFit <- I(list(c("X2007_X2008", "X2008_X2009", "X2009_X2010", "X2010_X2011", "X2011_X2012", "X2012_X2013")))
## 2026-12-19 "v14" (A): df12w07 with the kernel's reach at 5 km, so immigration has to carry attacks with no local
## source. In every year but 2009, 0-5% of attacked trees were > 2 km and ~0% > 5 km from the year before's attacks.
## The v12 2008-09 fit put the pulse into growth (booneShift 2.8, cold_tolerance at its bound) and a flat long kernel
## (CV 29), with ~0 immigrants. Forecasts with no further immigrants (the pulse is a one-off); rescore with TRUE later.
## Growth capped at 5x a year (maxGrowthRate; the user's figure, Barry Cooke may have a better one): Boone's curve
## peaks at ~1.7, but the v12 2008-09 fit had exp(booneShift) 17 x its covariates.
df14 <- transform(df12w07, .maxDistance = 5000, .maxGrowthRate = 5, .forecastImmigration = FALSE, .runSuffix = "_v14")
## 2026-12-20 "v14yr" (A): df14 after the year alignment (mpbRedTopSpread ec40fc9). Layers are green-attack years; each
## transition t0 -> tEnd now uses tEnd's wind (was tEnd - 2) and the climate of the winter ending tEnd (was t0's).
## The only change from v14, so v14 vs v14yr is the effect of the fix. X2007_X2008 is fitted for the first time.
df14yr <- transform(df14, .runSuffix = "_v14yr")
## 2026-12-20 "v15" (A): v14yr with Boone uncalibrated but for its density scale (no growth shift), no growth covariates,
## the kernel conserving dispersers (mpbutils#7), and Boone's climate term 1 - winter survival (Boone lowers growth as
## it rises; survival made mild winters lower growth). Growth beyond Boone is left to immigration, fitted jointly.
## v14yr: the kernel sent out 0.2-3x each source's dispersers, and the covariates sat at their +-3 bounds.
## No maxGrowthRate: Boone's own curve is the cap. Forecasts with no further immigrants (as v14); rescore with TRUE.
df15 <- transform(df14yr, .fitBooneShift = FALSE, .booneClimateInput = "mortality", .conserveDispersers = TRUE,
                  .maxGrowthRate = Inf, .runSuffix = "_v15")
df15$.growthCovariates <- I(list(NA_character_))
## v15 stopped 2026-12-20 ~22:00: uncalibrated Boone cannot grow faster than 0.44-1.27x with s = 1 - survival (1.72x at
## best), but Kevan's area grew 1.4-3.5x a year from local sources (0-5% of attacks > 2 km away, but 2009) in most
## years, with no relation to winter survival (2012: 3.5x after 13% survival). Boone's height in mpbutils is a
## placeholder ("somewhat arbitrary"); so:
## "v16" (A): Boone's shape with its height fitted (the shift), no climate term (s = 0), growth capped at 5x (the
## highest observed is 3.5x), the conserving kernel, no covariates, immigration fitted jointly.
df16 <- transform(df15, .fitBooneShift = TRUE, .booneClimateInput = "none", .maxGrowthRate = 5, .runSuffix = "_v16")
## v16 rescored 2026-12-21 with each window's fitted immigrants kept in its forecasts (v16 forecast none).
df16imm <- transform(df16, .forecastImmigration = TRUE, .validateOnly = TRUE)
## "v17" (A), 2026-12-21: v16 with Boone's crowding coefficient fitted (p_booneLog10Crowding, -4 to 0; Boone's 0.03).
## v16's fitted density scale (log10 1.2-1.9) put 160 attacks per cell at R 0.01-0.5, so its forecasts emptied the
## hottest cells within a year (h5 AUC < 0.5), but per uncontrolled tree those cells grew 1.6-1.8x in Kevan's data.
df17 <- transform(df16, .fitBooneCrowding = TRUE, .runSuffix = "_v17")
df17noDepl <- transform(df17, .forecastHostDepletion = FALSE, .validateOnly = TRUE) # v17 rescored, no pine removed in forecasts
## v17 rescored 2026-12-21 with the host as pine stems (hostDepletion "stems", the new default): the old host (about 6
## attacks per ha, from observed runs) emptied the most-attacked cells in one forecast year. Earlier outputs: _hostRuns.
df17stems <- transform(df17, .hostDepletion = "stems", .validateOnly = TRUE)
## "v18" (A), 2026-12-21: v17 + a fitted susceptible host per ha (p_log10HostPerHa); each cell's attacks scale with
## the share of its susceptible pine still standing (all its attacks so far, controlled ones too), in the fit and in
## forecasts, so the fit learns the host from how heavily attacked cells respond (hostDepletion "fitFraction").
df18 <- transform(df17, .hostDepletion = "fitFraction", .runSuffix = "_v18")
## v18 later windows (2026-12-21): does the fitted host drop once the outbreak collapses (2014-2020)? The six fitted
## windows are reused (windowsToFit is not in a fit's Cache key); the new ones end 2014-2020.
df18late <- df18
df18late$.windowsToFit <- I(list(sprintf("X%d_X%d", 2007:2019, 2008:2020)))
## 2026-12-22: rescore df18late with the third control scenario, treatShare (mpbRedTopSpread bdce1ec)
df18share <- transform(df18late, .validateOnly = TRUE)
## 2026-12-22: v17 with crowding fixed at 0 (growth rises with density and levels off), host = pine stems, the 12 windows
df19 <- transform(df17, .fitBooneCrowding = FALSE, .booneCrowding = 0, .hostDepletion = "stems", .runSuffix = "_v19")
df19$.windowsToFit <- I(list(sprintf("X%d_X%d", 2007:2019, 2008:2020)))
df19v <- transform(df19, .validateOnly = TRUE) # forecasts and scores of v19 (its first validate stopped on an error)
## 2026-12-22: v19 with every training length (2-13 years), the full validation design: 78 windows, the 12
## 2-year ones already fitted (same run name, so reused)
df19all <- df19
df19all$.windowsToFit <- I(list(unlist(lapply(2007:2018, function(s) sprintf("X%d_X%d", s, (s + 1):2019)))))
df19all$.concurrentFits <- 20 # 600 workers; it inherited 3 (90 workers on a ~700-core cluster)
## 2026-12-23: improvements one at a time on the frozen v19 fits (validate only). Scores now add the capture-curve
## area and the null model "same as last year + neighbours". Ref: the old forecast (rounded, cells <= 1.4 trees
## dropped; outputs _rounded); step 1: expected attacks, as the fit uses them
df20ref <- transform(df19all, .validateOnly = TRUE, .forecastRounding = TRUE)
df20ev <- transform(df19all, .validateOnly = TRUE, .forecastRounding = FALSE)
df20 <- rbind(df20ref, df20ev)
## step 3: + the mean wind of the flight years up to the window's end, not each forecast year's observed wind
df21wind <- transform(df20ev, .forecastWind = "meanToEnd")
## step 4: + scenario treatLearned, control in forecast years from a logistic rule fitted on each window's own years
df22ctl <- df21wind
## step 5: Ricker growth (flat per-tree growth allowed), no climate term; fitted first on the 21 windows ending by
## 2013 only, to choose the growth form there; later windows are the check
df23ricker <- transform(df22ctl, .validateOnly = FALSE, .growth = "Ricker", .fitRickerClimate = FALSE, .runSuffix = "_v23")
df23ricker$.windowsToFit <- I(list(unlist(lapply(2007:2012, function(s) sprintf("X%d_X%d", s, (s + 1):2013)))))
## step 6: forecast years 2+ grow each cell's negative binomial count, not its expected attacks (Allee + Jensen)
df24grow <- transform(df22ctl, .forecastExpectedGrowth = TRUE)
## kernel tests (after step 6), selection set = windows ending <= 2013 as in step 5:
## E1 the v19 fits forecast with immigration on (outputs without _noImmigration); E2 refit with no immigration term,
## so the kernel must carry the far new attacks; E3 refit with a 20 km reach (the long part averaged ~20 km but was
## held inside 5 km)
win13 <- I(list(unlist(lapply(2007:2012, function(s) sprintf("X%d_X%d", s, (s + 1):2013)))))
df25e1 <- transform(df24grow, .forecastImmigration = TRUE)
df25e2 <- transform(df24grow, .validateOnly = FALSE, .immigration = FALSE, .runSuffix = "_v25")
df25e3 <- transform(df24grow, .validateOnly = FALSE, .maxDistance = 2e4, .runSuffix = "_v25")
df25e1$.windowsToFit <- df25e2$.windowsToFit <- df25e3$.windowsToFit <- win13
df25e2$.concurrentFits <- df25e3$.concurrentFits <- 10 # 300 workers each, the two at once
df25 <- rbind(df25e1, df25e2, df25e3)
## E2 failed: with a 5 km reach and no immigrants, attacks > 5 km from last year's (2009: 560 cells, to 11.9 km; 0-11 cells
## in other years) have probability 0. E2b: no immigration, 20 km reach (covers every observed distance)
df25e2b <- transform(df25e2, .maxDistance = 2e4)
## 2026-12-24: the frozen step 6 model (df24grow's settings) refitted on areas B (kevanBuffer25) and D (ecoregions),
## each on its own data, on the selection set's 21 windows (win13); no estimates carried over from A
df26B <- transform(df24grow, .validateOnly = FALSE, .studyAreaType = "kevanBuffer25", .concurrentFits = 10, .runSuffix = "_v26")
df26D <- transform(df26B, .studyAreaType = "ecoregions")
df26B$.windowsToFit <- df26D$.windowsToFit <- win13
df26 <- rbind(df26B, df26D)
## 2026-12-24: A, step 6 + climate in growth: cold_tolerance and smi from Kevan's data, each year's area mean removed
## (growthCovariateCentring "yearMean"), forecasts with each cell's mean over the window's source years ("meanToEnd")
df27cov <- transform(df24grow, .validateOnly = FALSE, .concurrentFits = 10, .runSuffix = "_v27")
df27cov$.windowsToFit <- win13
df27cov$.growthCovariates <- I(list(c("cold_tolerance", "smi")))
## 2026-12-24: df28 (mpb_queue_v28survey.rds; rows in f4313d0) fitted B without the survey's polygons and with points capped at
## 100 trees, with and without surveyDetection "kevanYear". Dropped 2026-12-25: it removed real observations for about 0.01 AUC
## 2026-12-26: step 6 on A, validate only: forecasts with Kevan's actual controlled share each year ("actualShare"), as
## "none" has no control from the 2nd forecast year on, while about half of his trees were controlled. AUCPR in the scores
df29ctl <- df24grow
df29ctl$.suppressionScenarios <- I(list(c("none", "treatShare", "actualShare")))
## 2026-12-26: control effort as a process, from each window's own records: next years' share = its last year's
## ("treatLastShare"); compare with treatShare (the window's pooled share) and actualShare in df29ctl
df30last <- df24grow
df30last$.suppressionScenarios <- I(list("treatLastShare"))
## 2026-12-26: the same last-year share, spread over the cells as Kevan's crews did in the window's own years (large cells
## more often, not strictly first): controlling the largest first made the maps worse than no control
df31learn <- df24grow
df31learn$.suppressionScenarios <- I(list(c("treatLearned", "treatLearnedLastShare")))
## 2026-12-27: immigration as a random effect of the year (lognormal; median and sd fitted in each window), test on six
## windows of 4 transitions, against the v19 fits (one number every year) with immigration on and off in forecasts.
## 100 simulations per forecast give prediction intervals of the total
df32byYear <- df24grow
df32byYear$.windowsToFit <- I(list(sprintf("X%d_X%d", 2007:2012, 2011:2016)))
df32byYear$.suppressionScenarios <- I(list(c("none", "treatLearnedLastShare")))
df32byYear$.nForecastSims <- 100L
df32byYear$.immigrationByYear <- FALSE
df32byYear <- rbind(transform(df32byYear, .validateOnly = FALSE, .immigrationByYear = TRUE, .forecastImmigration = TRUE,
                              .concurrentFits = 6, .runSuffix = "_v32"),
                    transform(df32byYear, .forecastImmigration = TRUE),
                    df32byYear)
## 2026-12-27: + growth as a random effect of the year; 17 windows of 4, 6 and 8 transitions (the 6 above and 11 longer),
## against yearly immigration alone (refitted, all 17) and the v19 fits with immigration on and off
df33growth <- df32byYear
df33growth$.windowsToFit <- I(rep(list(c(sprintf("X%d_X%d", 2007:2012, 2011:2016), sprintf("X%d_X%d", 2007:2012, 2013:2018),
                                         sprintf("X%d_X%d", 2007:2011, 2015:2019))), 3))
df33growth$.growthByYear <- FALSE
df33growth$.runSuffix[1] <- "_v33"
df33growth$.concurrentFits[1] <- 10
df33growth <- rbind(transform(df33growth[1, ], .growthByYear = TRUE), df33growth)
## 2026-12-27: df33growth's two random-effect fits again, after two changes to the module: the growth cap (5x) no longer
## acts ahead of the year's growth in the fit (some v33 fits put every cell at the cap), and the density scale's upper bound is
## 10^6 (was 10^3; fits sat on it). The v19 rows are not rerun
df34growth <- df33growth[1:2, ]
df34growth$.runSuffix <- "_v34"
## 2026-12-27: df34growth's forecasts again from its saved fits: each window now simulates with its own seeds
df35seeds <- transform(df34growth, .validateOnly = TRUE)
## 2026-12-28: df31learn's forecasts (v19 fits, 78 windows) again: the scores now have the null model "same as last year +
## control" and the model and SALY+neighbours together
df36nulls <- df31learn
## 2026-12-28: B and D again from df26's saved fits: the scores now have AUCPR and the model and SALY+neighbours together.
## No control: neither area has control records of its own
df37BD <- transform(df26, .validateOnly = TRUE)
df37BD$.suppressionScenarios <- I(rep(list("none"), 2))
## 2026-12-28: B with Kevan's yearly controlled share as a stand-in for control, in the fit and the forecasts. One window,
## to test the code; the full refit waits for the mask of the area surveyed each year
df38test <- transform(df26B, .controlOffKevan = "kevanYear", .concurrentFits = 1, .runSuffix = "_v38test")
df38test$.windowsToFit <- I(list("X2009_X2012"))
df38test$.suppressionScenarios <- I(list(c("none", "treatLearnedLastShare")))
## df38test took control off the survey's trees, which are already those left by control; now it lowers the next year's
## expected attacks (mpbRedTopSpread controlOffKevan)
df39test <- transform(df38test, .runSuffix = "_v39test")
## 2026-12-29: the same on all 78 windows (df19all's). Provisional: the survey's blanks still count as zeros (no mask of the
## area surveyed each year)
df40Bctl <- transform(df39test, .concurrentFits = 20, .runSuffix = "_v40")
df40Bctl$.windowsToFit <- df19all$.windowsToFit
## 2026-12-29: B's method and inputs (survey, provincial pine, the same control share in every cell) on A's grid: does A's
## 1-year gain over SALY+neighbours come from Kevan's data or from the area?
df41Asurvey <- transform(df40Bctl, .studyAreaType = "kevanSurvey", .runSuffix = "_v41")
## 2026-12-29: which input? A on Kevan's data, refitted with one change each: (1) each year's control spread evenly over the
## attacked cells; (2) mpbPine's provincial pine map. Against the v19 fits (df36nulls); 10 windows at once each
df42A <- transform(df24grow, .validateOnly = FALSE, .concurrentFits = 10, .runSuffix = "_v42")
df42A$.suppressionScenarios <- I(list(c("none", "treatLearnedLastShare")))
df42A <- rbind(transform(df42A, .controlOnKevan = "yearShare", .pineOnKevan = "kevan"),
               transform(df42A, .controlOnKevan = "cells", .pineOnKevan = "pineMap"))
## 2026-12-30: the reference for df42A: the same settings with neither change, refitted because v19's fits used older module code.
df43A <- transform(df24grow, .validateOnly = FALSE, .concurrentFits = 20, .runSuffix = "_v43")
df43A$.suppressionScenarios <- df42A$.suppressionScenarios[1]
## 2026-12-30: the totals are too high in a typical year (B's fits by 3x on their own years). df43A, df41Asurvey and df40Bctl's
## fits, validate only, with growth scaled so each window's own median year has the right total (forecastTypicalGrowth).
df44typ <- lapply(list(transform(df43A, .controlOffKevan = "none"), df41Asurvey, df40Bctl), transform,
                  .validateOnly = TRUE, .forecastTypicalGrowth = TRUE)
df44cols <- Reduce(intersect, lapply(df44typ, names))
stopifnot(all(lengths(lapply(df44typ, names)) == length(df44cols)))
df44typ <- do.call(rbind, lapply(df44typ, `[`, df44cols))
df44b <- df44typ[2:3, ] # again: their factors had left out the control share (module bug); A's row was not affected
## 2026-12-30: A, fitted on whole sequences of 5 years on the model's own predictions, with the yearly totals in the likelihood
## (fitHorizon); immigration on in the fit and the forecasts. One window, to test and time it; growth is Boone as in df43A
df45test <- transform(df43A, .fitHorizon = 5L, .itermax = 500, .forecastImmigration = TRUE, .concurrentFits = 1, .runSuffix = "_v45test")
df45test$.windowsToFit <- I(list("X2007_X2014"))
## all 78 windows, a separate fit for each horizon (5, 2 and 1 years); 23 windows at once in all
df45seq <- do.call(rbind, Map(function(h, n) transform(df43A, .fitHorizon = h, .itermax = 1000, .forecastImmigration = TRUE,
                                                      .concurrentFits = n, .runSuffix = "_v45"), c(5L, 2L, 1L), c(14, 10, 13))) # was 14, 6, 3 until the 5-year fits finished
## 2027-01-01: df43A's fits, validate only, with immigrants in the forecasts, to compare with df45seq's (which have them)
df43imm <- transform(df43A, .forecastImmigration = TRUE, .validateOnly = TRUE)
## 2027-01-01: df43A with immigration differing by year (random effect; forecasts use the typical year's), all 78 windows:
## one number for every year makes windows starting in 2007-08 forecast thousands of immigrants a year from the 2009 pulse
df46byYear <- transform(df43A, .immigrationByYear = TRUE, .forecastImmigration = TRUE, .nForecastSims = 100L, .runSuffix = "_v46")
## 2027-01-01: df46byYear's fits, validate only: later forecast years' control share the last one, drawn from the window's own
## years (future control is not known), or the recorded one (what knowing it is worth)
df47ctl <- transform(df46byYear, .validateOnly = TRUE)
df47ctl$.suppressionScenarios <- I(list(c("treatLearnedLastShare", "treatLearnedDrawnShare", "treatLearnedActualShare")))
## 2027-01-01: df40Bctl's fits, validate only, with immigrants in the forecasts: B's half of the crossed scenarios
## (with and without immigration, control, SALY and neighbours)
df40Bimm <- transform(df40Bctl, .forecastImmigration = TRUE, .validateOnly = TRUE)
## 2026-12-22: counterfactual from the 2009-10 fit to 2020: no control at all vs each year's actual controlled share
df18cf <- df18share
df18cf$.windowsToFit <- I(list("X2009_X2010"))
df18cf$.suppressionScenarios <- I(list(c("noControl", "actualShare")))
df5 <- rbind(
  v5(.immigration = TRUE),                                          # B12: B6v4 + immigrants
  transform(v5(.immigration = TRUE), .kernel = "mixWeibull"),       # B13: B12 + long-distance kernel
  v5D(.immigration = TRUE),                                         # D12: Dv4 + immigrants
  transform(v5D(.immigration = TRUE), .kernel = "mixWeibull")       # D13: D12 + long-distance kernel
)
df <- df47ctl # A, control share drawn or actual, validate only: df47ctl, mpb_queue_v47ctl.rds; A, immigration by year, all 78 windows: df46byYear, mpb_queue_v46byYear.rds; B, df40Bctl with immigrants in the forecasts, validate only: df40Bimm, mpb_queue_v40Bimm.rds; A, df43A with immigrants in the forecasts, validate only: df43imm, mpb_queue_v43imm.rds; A, sequences of 5, 2 and 1 years, all 78 windows: df45seq, mpb_queue_v45seq.rds; A, 5-year sequences, one window: df45test, mpb_queue_v45test.rds; A survey and B again after the control-share fix: df44b, mpb_queue_v44b.rds; A, A survey and B, typical-year growth, validate only: df44typ, mpb_queue_v44typ.rds; A, refitted with the current code: df43A, mpb_queue_v43A.rds; A, control spread evenly; A, provincial pine: df42A, mpb_queue_v42A.rds; A's grid with B's inputs: df41Asurvey, mpb_queue_v41Asurvey.rds; B, stand-in control, all 78 windows: df40Bctl, mpb_queue_v40Bctl.rds; B, stand-in control on the next year, one window: df39test, mpb_queue_v39test.rds; B and D, df26 validate only, new scores: df37BD, mpb_queue_v37BD.rds; A, df31learn with the added null models in the scores: df36nulls, mpb_queue_v36nulls.rds; A, df34growth validate only, seeds by window: df35seeds, mpb_queue_v35seeds.rds; A, yearly growth and immigration, cap fixed: df34growth, mpb_queue_v34growth.rds; A, + yearly growth random effect: df33growth, mpb_queue_v33growth.rds; A, yearly immigration random effect, test windows: df32byYear, mpb_queue_v32byYear.rds; A, step 6 with last share spread as learned, validate only: df31learn, mpb_queue_v31learn.rds; A, step 6 with last control share, validate only: df30last, mpb_queue_v30last.rds; A, step 6 with actual control, validate only: df29ctl, mpb_queue_v29ctl.rds; B and D, frozen step 6 model: df26, mpb_queue_v26BD.rds; A, climate in growth: df27cov, mpb_queue_v27cov.rds; A, kernel test E2b: df25e2b, mpb_queue_v25e2b.rds; A, kernel tests E1-E3 after step 6: df25, mpb_queue_v25kernel.rds; A, step 6 expected growth in forecast years 2+: df24grow, mpb_queue_v24grow.rds; A, step 5 Ricker no climate, windows ending <= 2013: df23ricker, mpb_queue_v23ricker.rds; A, step 4 learned control: df22ctl, mpb_queue_v22ctl.rds; A, step 3 mean wind: df21wind, mpb_queue_v21wind.rds; A, steps one at a time on v19 (ref rounded + step 1 expected value): df20, mpb_queue_v20.rds; A, v19 all training lengths, 20 at once: df19all, mpb_queue_v19all20.rds; A, v19 validate only: df19v, mpb_queue_v19v.rds; A, v17 with crowding 0, stems host, windows to 2020: df19, mpb_queue_v19.rds; A, counterfactual from the 2009-10 fit, no control vs actual: df18cf, mpb_queue_v18cf.rds; A, v18late rescored with treatShare control: df18share, mpb_queue_v18share.rds; A, v18 + windows ending 2014-2020: df18late, mpb_queue_v18late.rds; A, v17 + fitted host fraction: df18, mpb_queue_v18.rds; A, v17 rescored, host = pine stems: df17stems, mpb_queue_v17stems.rds; A, v17 rescored without host depletion: df17noDepl, mpb_queue_v17noDepl.rds; A, v16 + fitted crowding: df17, mpb_queue_v17.rds; A, v16 rescored with immigration: df16imm, mpb_queue_v16imm.rds; A, Boone height fitted, no climate, cap 5x, conserving kernel: df16, mpb_queue_v16.rds; A, uncalibrated Boone, conserving kernel: df15, mpb_queue_v15.rds; A, v14 after the year alignment: df14yr, mpb_queue_v14yr.rds; A, 5 km reach, growth <= 5x, immigration carries the pulse: df14, mpb_queue_v14cap.rds; A plus the 2007-08 window: df12w07, mpb_queue_v12w07.rds; A benchmark rows: df12saly, mpb_queue_v12saly.rds; A, Boone with 3 x 3 neighbourhood: df13nb, mpb_queue_v13nb.rds; A, no pine removed: df12noDepl, mpb_queue_v12noDepl.rds; A scores, both suppression scenarios: df12score, mpb_queue_v12score.rds; B, real buffer: dfB13, mpb_queue_B13.rds; B v11 scores: dfBscore, mpb_queue_B11score.rds; B scores: dfBscore, mpb_queue_B11score.rds; A, Kevan age: df12k, mpb_queue_v12k.rds; A final tests: df12, mpb_queue_v12.rds; D pine x age: dfPine[c(1, 3), ], mpb_queue_pine2.rds; B: dfB, mpb_queue_B11.rds; pine: dfPine[2, ], mpb_queue_pine1.rds; SCANFI, all pine; the two age rows (dfPine[c(1, 3), ], mpb_queue_pine2.rds) need reproducible >= 3.3.0.9006

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = sum(is.na(df$status)),
  queue_path  = normalizePath("mpb_queue_v47ctl.rds", mustWork = FALSE), # v47ctl: df47ctl; v40Bimm: df40Bimm; v46byYear: df46byYear; v43imm: df43imm; v45seq: df45seq; v45test: df45test; v44b: df44b; v44typ: df44typ; v43A: df43A; v42A: df42A; v41Asurvey: df41Asurvey; v40Bctl: df40Bctl; v39test: df39test; v38test: df38test; v37BD: df37BD; v36nulls: df36nulls; v35seeds: df35seeds; v34growth: df34growth; v33growth: df33growth; v32byYear: df32byYear; v31learn: df31learn; v30last: df30last; v29ctl: df29ctl; v26BD: df26; v27cov: df27cov; v25e2b: df25e2b; v25kernel: df25; v24grow: df24grow; v23ricker: df23ricker; v22ctl: df22ctl; v21wind: df21wind; v20: df20; v19all20: df19all; v19all (3 at once, stopped): df19all; v19v: df19v; v19: df19; v18cf: df18cf; v18share: df18share; v18late: df18late; v18: df18; v17stems: df17stems; v17noDepl: df17noDepl; v17: df17; v16imm: df16imm; v16: df16; v15: df15; v14yr: df14yr; v14cap: df14; v12w07: df12w07; v12saly: df12saly; v13nb: df13nb; v12noDepl: df12noDepl; B13: dfB13; v12score: df12score; B11score: dfBscore; v12k: df12k; v12: df12; pine2: D age; B11: dfB; pine1: SCANFI; v8: df8, mpb_queue_v8.rds; v10: df10, mpb_queue_v10.rds; v9: df9, mpb_queue_v9.rds
  devPackages = c("PredictiveEcology/clusters@development (>= 0.0.104)", # one OpenMP thread per worker (clusters#83, merged); via the dev library while fits on the stable library run
                  "PredictiveEcology/mpbutils@development (>= 0.1.3.9008)", # mpbutils#9 (crowding)
                  "PredictiveEcology/reproducible@development (>= 3.3.0.9007)"), # #736 merged
  on_error    = "stop" # the pane keeps the error and traceback
)
