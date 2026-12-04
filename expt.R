## Runs combinations of global.R's settings, one tmux pane per run. Each pane sources global.R with its
## row of the queue (the queue's columns are global.R's defaultDots). Run inside tmux, from this folder:
##   Rscript expt.R
## A queue that exists is resumed (its DONE rows are not rerun); delete mpb_queue.rds to start over.

## install the packages once, here, so the workers only read the library
outs <- SpaDES.project::preRunSetupProject(file = "global.R", upTo = "params")

df <- data.frame(
  .studyAreaType = c("kevan", "kevanBuffer25", "ecoregions"), # B, C, D
  .res           = c(500,     500,             250)
)

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = NROW(df),
  queue_path  = normalizePath("mpb_queue.rds", mustWork = FALSE),
  on_error    = "stop" # the pane keeps the error and traceback
)
