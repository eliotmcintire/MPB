# Need bioconductor b/c MPBforecasting; need non `cloud.r-studio.org` because it is periodically blocked
repos <- c("https://predictiveecology.r-universe.dev", "https://bioconductor.org/packages/3.24/bioc/", "https://muug.ca/mirror/cran/")
if (!exists("getOrUpdatePkg"))
  source("https://raw.githubusercontent.com/PredictiveEcology/pemisc/refs/heads/development/R/getOrUpdatePkg.R")
getOrUpdatePkg(c("Require", "SpaDES.project"), c("2.1.1.9059", "0.1.1.9026")) # only install/update if required; Require >= 2.1.1.9059 keeps the higher version floor of two GitHub refs (Require#253)

# getOrUpdatePkg("pkgload")
# pkgload::load_all("~/GitHub/Require");pkgload::load_all("~/GitHub/clusters");
# pkgload::load_all("~/GitHub/SpaDES.project")
# remotes::install_github("PredictiveEcology/SpaDES.project@gitUpdates")
# debug(setupPackages)
inSim <- SpaDES.project::setupProject(
  ## expt.R runs combinations of these; each row of its queue sets them
  defaultDots = list(.studyAreaType = "kevan", # "kevan": Kevan Rastello's 50 x 50 km grid, fitted on his data;
                                               # "kevanBuffer25": his grid plus 25 km on each side, fitted on the modules' data;
                                               # "kevanSurvey": his grid, fitted on the modules' data (the aerial survey);
                                               # "ecoregions": LandR_MPB_studyArea's own study area, fitted on the modules' data
                     .res = 500,               # metres. "kevan*": a grid aligned with Kevan's; "ecoregions": 250 (LCC2005) or a multiple
                     .likelihoodCells = "attacked", # mpbRedTopSpread: "allPine" also scores unattacked pine cells
                     .growth = "Boone2011",    # mpbRedTopSpread dataset: "Ricker" fits the growth curve with the kernel; "Boone2011fit" calibrates Boone's
                     .windowsToFit = NA,       # e.g. c("X2009_X2010", "X2016_X2017"); NA: all
                     .omit2008 = TRUE,         # FALSE: also fit the windows spanning 2008-2009 (B2: the effect of the BC immigration)
                     .hostDepletion = "stems", # mpbRedTopSpread: host = pine stems per ha (stemsPerHaAvg); "fixed" the old run calibration (forecasts only); "fit" fits it; "fitFraction" fits it and attacks scale with the pine left
                     .kernel = "Weibull3",     # mpbRedTopSpread dispersalKernel: also "twodt", "GeneralizedGamma"
                     .fitNBsize = FALSE,       # TRUE: fit the negative binomial size (fixed 0.2 otherwise)
                     .stayHome = FALSE,        # TRUE: fit the share of dispersers that stay in their cell
                     .immigration = FALSE,     # TRUE: fit immigrants from outside the study area (a number, declining west to east)
                     .immigrationByYear = FALSE, # mpbRedTopSpread: TRUE: the number of immigrants varies between years (lognormal random effect)
                     .growthByYear = FALSE,    # mpbRedTopSpread: TRUE: growth varies between years too (needs .immigrationByYear)
                     .nForecastSims = 0L,      # mpbRedTopSpread validate: simulations per forecast (totals in forecastSims_*.csv)
                     .seedFits = NA,           # run names whose best fit per window starts the population (nested models)
                     .fitSeed = NA,            # random seed per fit; NA: not set
                     .nCoresNeeded = 30,       # workers per fit, and so DEoptim's population size (NP)
                     .growthCovariates = NA,   # Kevan's data columns added to log growth, e.g. c("cold_tolerance", "smi")
                     .controlOffKevan = "none", # mpbRedTopSpread, off Kevan's data: "kevanYear" uses his controlled share of each year in the fit
                     .controlOnKevan = "cells", # mpbRedTopSpread, on Kevan's data: "yearShare" spreads each year's control over all attacked cells
                     .pineOnKevan = "kevan",   # mpbRedTopSpread, on Kevan's data: "pineMap" uses mpbPine's map, not his pine density
                     .surveyDetection = "none", # mpbRedTopSpread, off Kevan's data: "kevanYear" scales each survey year to Kevan's counts
                     .initialPopMethod = "random", # "emulator": the starting population from spreadEmulator's GP search
                     .pineSource = "provincial", # mpbPine: "SCANFI" uses SCANFI 2005 pine cover instead of the AB/SK inventories
                     .pineMinAge = 0,          # mpbPine: pine in stands younger than this (SCANFI 2005 age) is no pine; 0: no age map
                     .pineAgeSource = "SCANFI", # Kevan's data: "kevan" takes the age from his data, not SCANFI 2010
                     .growthNeighbourhood = 1L, # mpbRedTopSpread: Boone's per-capita rate from the n x n mean (3: a cell and its 8 neighbours)
                     .forecastHostDepletion = TRUE, # mpbRedTopSpread validate: FALSE forecasts with no pine removed (a test)
                     .forecastImmigration = TRUE, # mpbRedTopSpread validate: FALSE forecasts with no immigrants ("no further immigration")
                     .forecastWind = "meanToEnd", # mpbRedTopSpread validate: "observed" uses each forecast year's own wind (before 2026-12-23)
                     .forecastExpectedGrowth = TRUE, # mpbRedTopSpread validate: FALSE grows the expected attacks themselves in forecast years 2+ (before 2026-12-23)
                     .itermax = 1000,          # mpbRedTopSpread: the most DEoptim generations per fit
                     .fitHorizon = NA,         # mpbRedTopSpread: a number: fit whole sequences of this many years, and the yearly totals; NA: one year at a time
                     .forecastTypicalGrowth = FALSE, # mpbRedTopSpread validate: TRUE scales growth so each window's own median year has the right total
                     .forecastRounding = FALSE, # mpbRedTopSpread validate: TRUE rounds each forecast year and drops cells <= 1.4 trees (before 2026-12-23)
                     .maxGrowthRate = Inf,     # mpbRedTopSpread: the most a cell's beetles multiply in a year (fit and forecast); Inf: no cap
                     .maxDistance = 1e5,       # mpbRedTopSpread: the kernel's reach (m); arrivals from further away are immigration
                     .fitBooneCrowding = FALSE, # mpbRedTopSpread Boone2011fit: TRUE fits the crowding coefficient (Boone's 0.03)
                     .booneCrowding = 0.03,    # mpbRedTopSpread Boone2011fit, crowding not fitted: its coefficient; 0 removes the fall at high density
                     .fitRickerClimate = TRUE, # mpbRedTopSpread Ricker: FALSE fixes the climate coefficient at 0 (no future overwinter climate in forecasts)
                     .fitBooneShift = TRUE,    # mpbRedTopSpread Boone2011fit: FALSE fixes the growth shift at 0 (density scale only)
                     .booneClimateInput = "mortality", # mpbRedTopSpread: Boone's s is 1 - winter survival; "survival": the fits before 2026-12-20
                     .conserveDispersers = TRUE, # mpbRedTopSpread: each source's dispersers sum to 1 over the reach; FALSE: the fits before 2026-12-20
                     .validateOnly = FALSE,    # TRUE: no fitting; validate (forecasts and scores) from the saved fits
                     .suppressionScenarios = c("none", "treatLargest", "treatShare", "treatLearned"), # mpbRedTopSpread validate: control scenarios (the module default); c("noControl", "actualShare"): the counterfactual
                     .runSuffix = "",
                     .concurrentFits = 15),    # windows fitted at once (30 workers each); lower it when several runs share the cluster         # appended to the run name, e.g. "_v2" for fits after a module change
  .studyAreaType = .studyAreaType,
  .res = .res,
  .runName = paste0(.studyAreaType, "_", .res, if (.likelihoodCells != "attacked") paste0("_", .likelihoodCells),
                    if (.growth != "Boone2011") paste0("_", .growth), if (!isTRUE(.omit2008)) "_with2008",
                    if (identical(.hostDepletion, "fit")) "_hostFit", if (identical(.hostDepletion, "fitFraction")) "_hostFrac", if (.kernel != "Weibull3") paste0("_", .kernel),
                    if (.maxDistance != 1e5) paste0("_reach", .maxDistance / 1000, "km"),
                    if (is.finite(.maxGrowthRate)) paste0("_maxR", .maxGrowthRate),
                    if (isTRUE(.conserveDispersers)) "_conserve", if (isFALSE(.fitBooneShift)) "_noShift",
                    if (identical(.growth, "Ricker") && isFALSE(.fitRickerClimate)) "_noClim",
                    if (isTRUE(.fitBooneCrowding)) "_crowdFit", if (!isTRUE(.fitBooneCrowding) && .booneCrowding != 0.03) paste0("_crowd", .booneCrowding),
                    if (.booneClimateInput != "survival") paste0("_boone", .booneClimateInput),
                    if (isTRUE(.fitNBsize)) "_nbSize", if (isTRUE(.stayHome)) "_stayHome",
                    if (isTRUE(.immigration)) paste0("_immigration", if (isTRUE(.immigrationByYear)) "ByYear"), if (isTRUE(.growthByYear)) "_growthByYear", if (.growthNeighbourhood > 1) paste0("_nb", .growthNeighbourhood),
                    if (!all(is.na(.growthCovariates))) paste0("_cov_", paste(.growthCovariates, collapse = "_")),
                    if (.controlOffKevan != "none") paste0("_ctl", .controlOffKevan),
                    if (.controlOnKevan != "cells") paste0("_ctl", .controlOnKevan), if (.pineOnKevan != "kevan") paste0("_", .pineOnKevan),
                    if (.surveyDetection != "none") paste0("_det", .surveyDetection),
                    if (!is.na(.fitHorizon)) paste0("_fitH", .fitHorizon),
                    if (!is.na(.fitSeed)) paste0("_seed", .fitSeed), if (.nCoresNeeded != 30) paste0("_NP", .nCoresNeeded),
                    if (.initialPopMethod != "random") paste0("_", .initialPopMethod),
                    if (.pineSource != "provincial") paste0("_", .pineSource), if (.pineMinAge > 0) paste0("_age", .pineMinAge, if (.pineAgeSource != "SCANFI") .pineAgeSource),
                    .runSuffix, if (!all(is.na(.windowsToFit))) "_someWindows"), # a subset never overwrites the full run's outputs
  ## every window's cluster may use any of these; clusters' planner places its workers where cores and memory are
  ## free, and its reservations ledger keeps the concurrent fits from overbooking a host
  coreForFit = c("localhost", "birds", "biomass", "camas", "carbon", "caribou", "coco",
                 "core", "dougfir", "fire", "mpb", "sbw", "abies", "pinus", "acer", "landr"), # kodama out 2026-12-12: its disk is full, so workers there fail to start
  concurrentFits = .concurrentFits, # windows fitted at once per run (30 workers each); the cluster has 704 cores
  paths = list(projectPath = "~/GitHub/MPB",
               cachePath = "cache",
               outputPath = file.path("outputs", .runName)),
  modules =
    paste0("achubaty/",
           c("LandR_MPB_studyArea@development"
           ,"mpbClimateData@development"
             ,"mpbMassAttacksData@master"
             ,"mpbPine@feat/pineMinAge" # PR #6; back to @development once merged
             ,"mpbRedTopSpread@kevanGrid")), # PR #2; back to @development once merged
  packages = c("terra", # "KevanRastello/MPBforecasting",
               "amc (HEAD)",
               "LandR (HEAD)", "usethis", "BioSIM", "googledrive"# ,
               # "PredictiveEcology/SpaDES.tools@pointDistance2"
               ),
  # require = c("reproducible", "MPBforecasting"),
  options = options(
    # gargle_oauth_email = "eliotmcintire@gmail.com",
    # gargle_oauth_cache = "~/.secret",
    # gargle_oauth_client = "web",
    "~/googledriveAuthentication.R", # has the above lines; each user can create their own file
    reproducible.useMemoise = TRUE,
    reproducible.memoisePersist = TRUE,
    # reproducible.showSimilar = 6,
    spades.useRequire = TRUE,
    # SpaDES.project.fast = FALSE,
    reproducible.inputPaths = "~/data", # This is for prepInputs hardlinks
    reproducible.objSize = FALSE,
    reproducible.showSimilar = FALSE,
    reproducible.cacheSaveFormat = "rds",
    # reproducible.useCache = TRUE,
    spades.moduleCodeChecks = FALSE,
    repos = unique(repos)),
  times = list(start = 2000, end = 2030),
  params = list(
    .globals = list(.useCache = c(".inputObjects", "init"),
                    lowMemory = TRUE, .plots = c("png"), .runName = .runName),
    mpbClimateData = list(usePrerun = FALSE,
                          ## BioSIM covariates where Kevan's data aren't used (useKevan FALSE)
                          growthCovariates = if (.studyAreaType != "kevan") as.character(.growthCovariates) else NA_character_,
                          ## D's windows fly 2006-2011 (B's: A's four windows, 2009-2013); BioSIM takes ~40 min per covariate per 8 years on D at 5 km
                          growthCovariateYears = if (.studyAreaType == "ecoregions") 2005:2012 else
                            if (.studyAreaType == "kevanBuffer25") 2009:2014 else NA_integer_),
    mpbPine = list(pineSource = .pineSource, pineMinAge = .pineMinAge),
    LandR_MPB_studyArea = list(useKevan = if (.studyAreaType == "ecoregions") FALSE), # NULL: studyAreaLRG
    mpbRedTopSpread =
      list(type = if (isTRUE(.validateOnly)) "validate" else c("fit", "validate"),
           useKevan = if (.studyAreaType != "kevan") FALSE, # NULL: fit on Kevan's data (pointsA)
           coarseFactor = if (.studyAreaType == "ecoregions") .res / 250 else 1,
           likelihoodCells = .likelihoodCells,
           dataset = .growth,
           windowsToFit = .windowsToFit,
           suppressionScenarios = .suppressionScenarios,
           hostDepletion = .hostDepletion,
           dispersalKernel = .kernel,
           fitNBsize = .fitNBsize,
           stayHome = .stayHome,
           immigration = .immigration,
           immigrationByYear = .immigrationByYear,
           growthByYear = .growthByYear,
           nForecastSims = as.integer(.nForecastSims),
           seedFits = .seedFits,
           fitSeed = as.integer(.fitSeed),
           nCoresNeeded = as.integer(.nCoresNeeded),
           growthCovariates = as.character(.growthCovariates),
           controlOffKevan = .controlOffKevan,
           controlOnKevan = .controlOnKevan,
           pineOnKevan = .pineOnKevan,
           surveyDetection = .surveyDetection,
           initialPopMethod = .initialPopMethod,
           pineMinAge = .pineMinAge, # Kevan's data only; mpbPine's does it elsewhere
           pineAgeSource = .pineAgeSource,
           forecastHostDepletion = .forecastHostDepletion,
           forecastImmigration = .forecastImmigration,
           forecastRounding = .forecastRounding,
           forecastExpectedGrowth = .forecastExpectedGrowth,
           itermax = .itermax,
           fitHorizon = as.integer(.fitHorizon),
           forecastTypicalGrowth = .forecastTypicalGrowth,
           forecastWind = .forecastWind,
           maxDistance = .maxDistance,
           maxGrowthRate = .maxGrowthRate,
           fitBooneShift = .fitBooneShift,
           fitRickerClimate = .fitRickerClimate,
           fitBooneCrowding = .fitBooneCrowding,
           booneCrowding = .booneCrowding,
           booneClimateInput = .booneClimateInput,
           conserveDispersers = .conserveDispersers,
           growthNeighbourhood = as.integer(.growthNeighbourhood),
           omitTransitions = if (isTRUE(.omit2008) && .studyAreaType %in% c("kevan", "kevanSurvey", "kevanBuffer25")) "X2008_X2009", # immigration from BC: its cause is outside these grids
           # .useCache = c(".inputObjects", "init", "dispersalFit"),
           # .runName = "MPB",
           coresForPrediction = 10, # ~20 GB each; keep mega under ~800 GB
           coresListForFitting = rep(list(coreForFit), concurrentFits) |> setNames(seq_len(concurrentFits))# NA
             # {df <- data.table::data.table(
             #   core = coreForFit,
             #   # paste0("n", c(14, 54, 105))),
             #   ncores = c(80, rep(48, length.out = length(coreForFit) - 1))# , rep(16, 3))
             # )
             # df[, ncoresUse := 30]#round(0.75 * ncores)]
             # df2 <- data.table::data.table(core = rep(df$core, df$ncoresUse))
             # data.table::setorder(df2, core)
             # df2[, `:=`(coreID = cumsum(c(0, diff(as.factor(core)))))]
             # iterID <- rep(seq(ceiling(NROW(df2)/30)), each = 30)
             # df2[, split := iterID[seq(NROW(df2))]]
             # df3 <- df2[, .(hasEnough = .N == 30), by = "split"][hasEnough %in% TRUE]
             # df2 <- df2[df3, on = "split"]
             # df <- split(df2, by = "split")
             # lapply(df, function(x) x$core)}
      )),


  Restart = TRUE,
  resultsLRG = {
    data_url <- "https://drive.google.com/file/d/1fo4DDEQU3wum8PkRtvXnaI2xGTm2NTEu/view?usp=sharing" # Kevan, 2026-12
    destination_folder = "inputs"
    destination_file_name = "rastelloMPBdata_area1_updated.rds"

    data <- MPBforecasting::import_data(
      # email = email,
      shared_url = data_url,
      destination_folder = destination_folder,
      destination_file_name = destination_file_name
    ) |> reproducible::Cache()
    # Prepare the data
    MPBforecasting::prepare_data(data) |> reproducible::Cache()
    },
  pointsA = {
    pointsA <- sf::st_as_sf(resultsLRG$processed_data, coords = c("longitude", "latitude")) |>
    reproducible::Cache(.cacheExtra = attr(resultsLRG, "tags"), omitArgs = "x")
    sf::st_crs(pointsA) <- 4326
    pointsA
  },
  studyAreaLRG = {
    print("start")
    bbp <- {
      sf::st_union(pointsA) |>
        sf::st_convex_hull()
    } |> reproducible::Cache(.cacheExtra = attr(pointsA, "tags"), omitArgs = "x")
    sf::st_crs(bbp) <- 4326
    print("end")
    terra::vect(bbp)
  },
  ## "kevan*": the template every module projects to, aligned with Kevan's 500 m grid (EPSG:3400);
  ## "ecoregions": NULL, and LandR_MPB_studyArea makes its own
  rasterToMatch = if (.studyAreaType %in% c("kevan", "kevanSurvey", "kevanBuffer25")) {
    xy <- sf::st_coordinates(sf::st_transform(pointsA[!duplicated(pointsA$cellID), ], 3400))
    rtm <- terra::rast(xmin = min(xy[, 1]) - 250, xmax = max(xy[, 1]) + 250,
                       ymin = min(xy[, 2]) - 250, ymax = max(xy[, 2]) + 250,
                       resolution = 500, crs = "EPSG:3400")
    if (.studyAreaType == "kevanBuffer25") rtm <- terra::extend(rtm, 25000 / 500)
    if (.res != 500) rtm <- terra::rast(terra::ext(rtm), resolution = .res, crs = terra::crs(rtm))
    terra::init(rtm, 1L)
  }
  # , useGit = "eliotmcintire"
)



if (FALSE) {
  devtools::install("~/GitHub/SpaDES.project", upgrade = FALSE)
  devtools::install("~/GitHub/reproducible", upgrade = FALSE)
  devtools::install("~/GitHub/SpaDES.core", upgrade = FALSE)
  devtools::install("~/GitHub/SpaDES.tools", upgrade = FALSE)
  devtools::install("~/GitHub/Require", upgrade = FALSE)
  devtools::install("~/GitHub/mpbutils", upgrade = FALSE)
  devtools::install("~/GitHub/clusters", upgrade = FALSE);
  reinstall <- FALSE
}
sim <- SpaDES.core::simInitAndSpades2(inSim)

# maps <- lapply(mget(grep("studyArea", ls(sim), value = TRUE), envir = envir(sim)), terra::vect)
# maps <- append(maps, list(propPine = sim$propPineRas))
# area1 <- prepInputs(url = "https://drive.google.com/file/d/1rMTn8TvVq4qjmSwi-Cei0CCc7_p0gg07/view?usp=drive_link")
# maps <- append(list(area1), maps)
# names(maps)[1] <- "rasterToMatch_area1"
# plotSAsLeaflet(sim)

# MPB_3 -- change p_advectionMap to -5 to 5 -- only 7 machines (2 on localhost)
# MPB_4 -- change p_advectionMap to -25 to 5 -- only 7 machines (2 on localhost)
# MPB_5 -- fixed the metadata p_advectionMap to 0 to 500 -- 9 machines
# MPB_6 -- much larger metadata p_advectionMap after assessing manually to 100 to 50000 -- 9 machines
# MPB_7 -- with MPBforecasting combinations; larger upper limit for p_advetionMag
# MPB_9 -- p_avectionMag now is 0 to 2, windDir and windSpeed are from tminus1

# clusters::rmIncompleteDups(out$paths$outputPath)
