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
                               .growth = "Boone2011fit", .omit2008 = TRUE, .fitNBsize = TRUE, .hostDepletion = "fixed",
                               .kernel = "Weibull3", .runSuffix = "_v2", .concurrentFits = 4, status = NA, ...)
df <- rbind(
  v2(),                                            # B6: B3 on the new optimizer, NB size fitted
  transform(v2(), .hostDepletion = "fit"),         # B7: B6 + fitted host per ha
  transform(v2(), .kernel = "twodt"),              # B8: B6 with the 2Dt kernel
  transform(v2(), .kernel = "GeneralizedGamma"),   # B9: B6 with the generalized gamma kernel
  transform(v2(), .kernel = "mixWeibull"),         # B10: B6 with a short (no wind) + long (wind) Weibull mixture
  transform(v2(), .studyAreaType = "ecoregions", .likelihoodCells = "attacked", .concurrentFits = 6) # D on v2
)

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = sum(is.na(df$status)),
  queue_path  = normalizePath("mpb_queue.rds", mustWork = FALSE),
  on_error    = "stop" # the pane keeps the error and traceback
)
