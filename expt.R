## Runs combinations of global.R's settings, one tmux pane per run. Each pane sources global.R with its
## row of the queue (the queue's columns are global.R's defaultDots). Run inside tmux, from this folder:
##   Rscript expt.R
## The queue, mpb_queue.rds, is resumed if it exists (its DONE rows are not rerun); delete it to start over.

## status: "SKIP" keeps a row from running; NA runs it (and clears an earlier SKIP)
Require::Install("PredictiveEcology/SpaDES.project@paneTitleStatus (>= 1.2.0.9052)") # SpaDES.project#249 and #251 (status in pane title); @development once merged

## install the packages once, here, so the workers only read the library
outs <- SpaDES.project::preRunSetupProject(file = "global.R", upTo = "params")

df <- data.frame(
  .studyAreaType   = c("kevan",   "kevanBuffer25", "ecoregions", "kevan",  "kevan",        "kevan"), # B, C, D, B2, B3, B4
  .res             = c(500,       500,             500,          500,      500,            500), # D at 250 m took ~1-2 weeks (11 min median per generation); 500 m as B
  .likelihoodCells = c("allPine", "allPine",       "attacked",   "allPine", "allPine",      "allPine"),
  .growth          = c("Ricker",  "Ricker",        "Boone2011fit", "Ricker", "Boone2011fit", "Boone2011fit"), # Ricker: fitted growth (Kevan's densities sit below the Boone curve's Allee threshold); C matches B; D, B3, B4: Boone's curve calibrated
  .omit2008        = c(TRUE,      TRUE,            TRUE,         FALSE,    TRUE,           FALSE), # B2, B4 = B, B3 plus the windows spanning 2008-2009
  status           = c("SKIP",    "SKIP",          NA,           "SKIP",   "SKIP",         "SKIP") # B done 2026-12-08; C 2026-12-09; B2, B3, B4 2026-12-10 (queues mpb_queue_2026-12-10_B2B3.rds, _B4.rds); D relaunched 2026-12-10 at 250 m (queue mpb_queue_2026-12-11_D250.rds, 17 windows fitted), 2026-12-11 at 500 m
)

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = sum(is.na(df$status)),
  queue_path  = normalizePath("mpb_queue.rds", mustWork = FALSE),
  on_error    = "stop" # the pane keeps the error and traceback
)
