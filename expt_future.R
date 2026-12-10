## Like expt.R, but the workers are background R processes (SpaDES.project::experimentFuture), not tmux
## panes. Each worker logs to logs/expt_future/. Run from this folder:
##   Rscript expt_future.R
## Test row: B3 (calibrated Boone) on one window, whose fit comes from the cache.

Require::Install("PredictiveEcology/SpaDES.project@paneTitleStatus (>= 1.2.0.9052)")
outs <- SpaDES.project::preRunSetupProject(file = "global.R", upTo = "params")

df <- data.frame(
  .studyAreaType   = "kevan",
  .res             = 500,
  .likelihoodCells = "allPine",
  .growth          = "Boone2011fit",
  .omit2008        = TRUE,
  .windowsToFit    = "X2009_X2010"
)

ef <- SpaDES.project::experimentFuture(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = 1L,
  queue_path  = normalizePath("mpb_queue_future_test.rds", mustWork = FALSE),
  log_dir     = "logs/expt_future",
  on_error    = "stop"
)
SpaDES.project::awaitExperimentFuture(ef)
print(SpaDES.project::queueRead(ef$queue_path))
