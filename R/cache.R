# Results are cached as .rds files, one per distinct request.

cache_dir <- function() {
  getOption("montrealR.cache_dir", tools::R_user_dir("montrealR", which = "cache"))
}

cache_path <- function(request) {
  file.path(cache_dir(), paste0(rlang::hash(request), ".rds"))
}

#' Return a cached result, or compute and cache it
#' @param request A list describing the request; it is the cache key.
#' @param fetch A function of no arguments that fetches the result.
#' @noRd
with_cache <- function(request, fetch, refresh = FALSE) {
  path <- cache_path(request)
  if (!refresh && file.exists(path)) {
    return(readRDS(path))
  }
  result <- fetch()
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  saveRDS(result, path)
  result
}

#' Clear montrealR's cache
#'
#' [mtl_get()] keeps every result on disk so re-running a script doesn't
#' download it again, and [mtl_catalog()] keeps the day's Catalog. This
#' deletes all of them. To refresh a single result,
#' use `mtl_get(refresh = TRUE)` instead.
#'
#' The cache lives in `tools::R_user_dir("montrealR", "cache")`; set
#' `options(montrealR.cache_dir = )` to use another folder.
#'
#' @return The number of cached results deleted, invisibly.
#' @export
mtl_clear_cache <- function() {
  files <- list.files(cache_dir(), pattern = "\\.rds$", full.names = TRUE)
  unlink(files)
  cli::cli_inform("Deleted {length(files)} cached result{?s}.")
  invisible(length(files))
}
