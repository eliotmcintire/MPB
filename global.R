.runName <- "SmallSA_wKRdata"
# Need bioconductor b/c MPBforecasting; need non `cloud.r-studio.org` because it is periodically blocked
repos <- c("https://predictiveecology.r-universe.dev", "https://bioconductor.org/packages/3.20/bioc/", "https://muug.ca/mirror/cran/")
if (!exists("getOrUpdatePkg"))
  source("https://raw.githubusercontent.com/PredictiveEcology/pemisc/refs/heads/development/R/getOrUpdatePkg.R")
getOrUpdatePkg(c("Require", "SpaDES.project"), c("1.0.1.9003", "0.1.1.9026")) # only install/update if required

# getOrUpdatePkg("pkgload")
# pkgload::load_all("~/GitHub/Require");pkgload::load_all("~/GitHub/clusters");
# pkgload::load_all("~/GitHub/SpaDES.project")
# remotes::install_github("PredictiveEcology/SpaDES.project@gitUpdates")
# debug(setupPackages)
inSim <- SpaDES.project::setupProject(
  coreForFit = c("localhost"),
                 # c("birds", "biomass", "camas", "carbon", "caribou", "coco",
                 #   "core", "dougfir", "fire", "mpb", "sbw"#, "mega"
                 #   # "acer", "abies", "pinus"
                 #   )
                 # ),
  paths = list(projectPath = "~/GitHub/MPB",
               cachePath = "cache"),
  modules =
    paste0("achubaty/",
           c("LandR_MPB_studyArea@development"
           ,"mpbClimateData@master"
             ,"mpbMassAttacksData@master"
             ,"mpbPine@master"
             ,"mpbRedTopSpread@master")),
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
    spades.useRequire = FALSE,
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
    mpbClimateData = list(usePrerun = FALSE),
    mpbRedTopSpread =
      list(type = c("fit", "validate"),
           # .useCache = c(".inputObjects", "init", "dispersalFit"),
           # .runName = "MPB",
           coresForPrediction = 40,
           coresListForFitting = lapply(coreForFit, function(x) x) |> setNames(seq_along(coreForFit))# NA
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
    data_url <- "https://drive.google.com/file/d/1IH5Ko7OmgVAo_nKIrqo8XNBXzGLVtmB1/view?usp=sharing"
    destination_folder = "inputs"
    destination_file_name = "rastelloMPBdata.RData"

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

# pkgload::load_all("~/GitHub/reproducible");
# pkgload::load_all("~/GitHub/Require");
# pkgload::load_all("~/GitHub/SpaDES.project");
# pkgload::load_all("~/GitHub/clusters");
# pkgload::load_all("~/GitHub/SpaDES.core");
# pkgload::load_all("~/GitHub/SpaDES.tools");
# pkgload::load_all("~/GitHub/LandR")
# sim <- SpaDES.core::loadSimList(fn)
# reproducible::clearCache(Function = "restartOrSimInitAndSpades", after = Sys.time() - 3600*12)
# clearCache(cacheId = "8b5b91acb3a2e673"); clearCache(cacheId = "170f2d993549084e"); clearCache(cacheId = "ca5957e708f9cb85"); clearCache(cacheId = "f826928316a2e7be")
# out$params$mpbRedTopSpread$coresListForFitting <- list(NA)
# options("memoise" = FALSE)
# fn <- "simPreDispersalFit.qs"
# sim <- SpaDES.core::restartOrSimInitAndSpades(inSim, fn)
# pkgload::load_all("~/GitHub/reproducible");
# pkgload::load_all("~/GitHub/SpaDES.core");
# pkgload::load_all("~/GitHub/clusters");
sim <- SpaDES.core::simInitAndSpades2(inSim)
# , interval = 0.2))
# htmlwidgets::saveWidget(pf1, "pf1.html")
# options("memoise" = TRUE)
# clearCache(Function = "restartOrSimInitAndSpades", after = Sys.time() - 3600*12)
# clearCache(Function = "dispersalFit", after = Sys.time() - 3600*12)
# (pf3 <- profvis::profvis(sim <- SpaDES.core::restartOrSimInitAndSpades(out, fn), interval = 0.2))
# sim <- restartOrSimInitAndSpades(out, fn) |> Cache()
# saveState(file = fn)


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
