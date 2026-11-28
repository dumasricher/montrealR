# Formats montrealR can turn into an R object, in upper case.
readable_formats <- c("CSV", "GEOJSON")

#' List the Resources of a Dataset
#'
#' A Dataset on the Portal groups one or more Resources (files or tables).
#' Use this to find the `id` of the Resource you want to pass to [mtl_get()].
#'
#' @param dataset The Dataset's short name, as it appears in its Portal URL:
#'   `"permis-construction"` for
#'   <https://donnees.montreal.ca/dataset/permis-construction>.
#'
#' @return A tibble with one row per Resource and the columns:
#'   * `id`: the Resource's id, to pass to `mtl_get(resource = )`.
#'   * `title`: the Resource's title on the Portal (never translated).
#'   * `format`: the file format as given by the Portal (`"CSV"`, `"GeoJSON"`, ...).
#'   * `size`: size in bytes, when the Portal knows it.
#'   * `readable`: whether montrealR can import it (CSV and GeoJSON for now).
#'   * `queryable`: whether it is in the Portal's DataStore, so `mtl_get()`
#'     can filter it with `select`/`where` before downloading.
#'   * `last_modified`: when the Resource last changed.
#'   * `url`: where the file can be downloaded.
#' @export
#' @examplesIf interactive()
#' mtl_resources("permis-construction")
mtl_resources <- function(dataset) {
  check_string(dataset)
  call <- rlang::current_env()
  result <- tryCatch(
    portal_action("package_show", query = list(id = dataset)),
    montrealR_not_found = function(e) {
      cli::cli_abort(
        c(
          "Dataset {.val {dataset}} was not found on the Portal.",
          "i" = "Use the short name from the Dataset's URL, e.g. {.val permis-construction}."
        ),
        class = "montrealR_not_found",
        call = call
      )
    }
  )
  resources_tibble(result$resources)
}

resources_tibble <- function(res) {
  n <- NROW(res)
  col <- function(name, default = NA) {
    if (n > 0 && name %in% names(res)) res[[name]] else rep(default, n)
  }
  format <- as.character(col("format", NA_character_))
  tibble::tibble(
    id = as.character(col("id", NA_character_)),
    title = as.character(col("name", NA_character_)),
    format = format,
    size = as.numeric(col("size", NA_real_)),
    readable = toupper(format) %in% readable_formats,
    queryable = vapply(col("datastore_active", FALSE), isTRUE, logical(1)),
    last_modified = parse_portal_time(col("last_modified", NA_character_)),
    url = as.character(col("url", NA_character_))
  )
}

parse_portal_time <- function(x) {
  x <- as.character(x)
  as.POSIXct(sub("\\.\\d+$", "", x), format = "%Y-%m-%dT%H:%M:%S", tz = "UTC")
}

check_string <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (!rlang::is_string(x) || !nzchar(x)) {
    cli::cli_abort("{.arg {arg}} must be a single, non-empty string.", call = call)
  }
}
