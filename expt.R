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
df <- rbind(
  v5(.immigration = TRUE),                                          # B12: B6v4 + immigrants
  transform(v5(.immigration = TRUE), .kernel = "mixWeibull"),       # B13: B12 + long-distance kernel
  v5D(.immigration = TRUE),                                         # D12: Dv4 + immigrants
  transform(v5D(.immigration = TRUE), .kernel = "mixWeibull")       # D13: D12 + long-distance kernel
)

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = sum(is.na(df$status)),
  queue_path  = normalizePath("mpb_queue_v5.rds", mustWork = FALSE), # v4's mpb_queue.rds still has Dv4 running
  on_error    = "stop" # the pane keeps the error and traceback
)
