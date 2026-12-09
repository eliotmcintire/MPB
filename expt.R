## Runs combinations of global.R's settings, one tmux pane per run. Each pane sources global.R with its
## row of the queue (the queue's columns are global.R's defaultDots). Run inside tmux, from this folder:
##   Rscript expt.R
## The queue, mpb_queue.rds, is resumed if it exists (its DONE rows are not rerun); delete it to start over.

## status: "SKIP" keeps a row from running; NA runs it (and clears an earlier SKIP)
Require::Install("PredictiveEcology/SpaDES.project@paneTitleStatus (>= 1.2.0.9052)") # SpaDES.project#249 and #251 (status in pane title); @development once merged

## install the packages once, here, so the workers only read the library
outs <- SpaDES.project::preRunSetupProject(file = "global.R", upTo = "params")

df <- data.frame(
  .studyAreaType   = c("kevan",   "kevanBuffer25", "ecoregions"), # B, C, D
  .res             = c(500,       500,             250),
  .likelihoodCells = c("allPine", "allPine",       "attacked"),
  .growth          = c("Ricker",  "Ricker",        "Boone2011"), # Ricker: fitted growth (Kevan's densities sit below the Boone curve's Allee threshold); C matches B
  status           = c("SKIP",    NA,              "SKIP") # B done 2026-12-08 (Ricker); C refit like B; D not yet
)

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = sum(is.na(df$status)),
  queue_path  = normalizePath("mpb_queue.rds", mustWork = FALSE),
  on_error    = "stop" # the pane keeps the error and traceback
)
