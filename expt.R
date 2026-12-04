## Runs combinations of global.R's settings, one tmux pane per run. Each pane sources global.R with its
## row of the queue (the queue's columns are global.R's defaultDots). Run inside tmux, from this folder:
##   Rscript expt.R
##   MPB_TYPES=ecoregions Rscript expt.R   (only those .studyAreaType rows, comma-separated)
## Each selection has its own queue, mpb_queue_<types>.rds. A queue that exists is resumed (its DONE rows
## are not rerun); delete it to start over.

## install the packages once, here, so the workers only read the library
outs <- SpaDES.project::preRunSetupProject(file = "global.R", upTo = "params")

df <- data.frame(
  .studyAreaType = c("kevan", "kevanBuffer25", "ecoregions"), # B, C, D
  .res           = c(500,     500,             250)
)
types <- strsplit(Sys.getenv("MPB_TYPES", paste(df$.studyAreaType, collapse = ",")), ",")[[1]]
df <- df[df$.studyAreaType %in% types, , drop = FALSE]
if (!NROW(df)) stop("MPB_TYPES matches no .studyAreaType: ", paste(types, collapse = ", "))

if (!nzchar(Sys.getenv("TMUX"))) stop("Run expt.R inside tmux")
SpaDES.project::experimentTmux(
  df          = df,
  global_path = normalizePath("global.R"),
  n_workers   = NROW(df),
  queue_path  = normalizePath(paste0("mpb_queue_", paste(df$.studyAreaType, collapse = "_"), ".rds"), mustWork = FALSE),
  on_error    = "stop" # the pane keeps the error and traceback
)
