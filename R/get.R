#' Import a Resource from the Portal
#'
#' Fetches one Resource of a Dataset and returns it ready to use: a tibble
#' for CSV, an `sf` object for GeoJSON.
#'
#' @section Downloading or querying:
#' Without `select`, `where` or `limit`, the whole file is downloaded.
#' With any of them, the Resource is queried on the Portal's DataStore and
#' only the matching rows and columns are transferred, which is much
#' faster for large Resources. Only Resources marked `queryable` in
#' [mtl_resources()] can be queried; asking to filter any other Resource is
#' an error rather than a silent full download.
#'
#' `select` and `where` are pieces of PostgreSQL. Column names that contain
#' capitals, spaces or accents must be wrapped in double quotes
#' (`where = "\"stationId\" = '03'"`). Every DataStore column is stored
#' as text, so compare with quoted values (`annee = '2020'`) or cast them
#' (`annee::int >= 2020`). Either way, the result's columns are converted
#' to numbers and dates exactly as if the file had been downloaded.
#'
#' @section Caching:
#' Results are cached on disk, so running the same call again is instant.
#' The cache is keyed on the Resource's last modification on the Portal, so
#' an updated Resource is fetched again automatically; use `refresh = TRUE`
#' to force a fresh copy, or [mtl_clear_cache()] to empty the cache.
#'
#' @param dataset The Dataset's short name, as it appears in its Portal URL:
#'   `"permis-construction"` for
#'   <https://donnees.montreal.ca/dataset/permis-construction>.
#' @param resource The `id` of the Resource to import, from
#'   [mtl_resources()]. Can be left out when the Dataset has only one
#'   Resource montrealR can read.
#' @param select Columns to return, as SQL, e.g.
#'   `"arrondissement, date_emission"`. Defaults to all columns.
#' @param where A SQL condition rows must meet, e.g.
#'   `"arrondissement = 'Verdun'"`.
#' @param limit The maximum number of rows to return. Defaults to all
#'   matching rows; set it to e.g. `100` for a quick look.
#' @param as_sf If `TRUE`, turn the coordinate columns into point
#'   geometries and return an `sf` object (requires the sf package). Handy
#'   to map a queried CSV instead of downloading a much larger GeoJSON.
#'   GeoJSON Resources are always returned as `sf`.
#' @param coords The longitude and latitude column names, in that order.
#'   By default, montrealR looks for `longitude`/`latitude`, `long`/`lat`,
#'   `lon`/`lat` or `lng`/`lat`. If you use `select`, include them.
#' @param crs The coordinate reference system of `coords`. Defaults to
#'   WGS 84 (EPSG:4326), which longitude/latitude columns use.
#' @param refresh If `TRUE`, ignore the cache and fetch from the Portal.
#'
#' @return A tibble, or an `sf` object for GeoJSON Resources and when
#'   `as_sf = TRUE`. Column names and values are exactly as the City
#'   publishes them.
#' @seealso [mtl_resources()] to find Resource ids, [mtl_clear_cache()].
#' @export
#' @examplesIf interactive()
#' # Summary statistics on building permits (small CSV)
#' mtl_get("permis-construction", resource = "6f875764-9353-43ee-9b7e-0a6abb647c7c")
#'
#' # Only Verdun's recent permits, queried on the Portal instead of
#' # downloading the whole 190 MB file
#' mtl_get(
#'   "permis-construction",
#'   resource = "5232a72d-235a-48eb-ae20-bb9d501300ad",
#'   select = "date_emission, description_type_demande, nb_logements",
#'   where = "arrondissement = 'Verdun' AND date_emission >= '2024-01-01'"
#' )
#'
#' # The same permits as points on a map
#' verdun <- mtl_get(
#'   "permis-construction",
#'   resource = "5232a72d-235a-48eb-ae20-bb9d501300ad",
#'   where = "arrondissement = 'Verdun' AND date_emission >= '2024-01-01'",
#'   as_sf = TRUE
#' )
#' plot(sf::st_geometry(verdun))
mtl_get <- function(dataset, resource = NULL, select = NULL, where = NULL,
                    limit = NULL, as_sf = FALSE, coords = NULL, crs = 4326,
                    refresh = FALSE) {
  check_string(dataset)
  if (!is.null(select)) check_string(select)
  if (!is.null(where)) check_string(where)
  if (!is.null(limit)) check_limit(limit)
  if (!rlang::is_bool(as_sf)) cli::cli_abort("{.arg as_sf} must be `TRUE` or `FALSE`.")
  if (!is.null(coords) && (!is.character(coords) || length(coords) != 2)) {
    cli::cli_abort("{.arg coords} must be two column names: longitude, then latitude.")
  }

  resources <- mtl_resources(dataset)
  chosen <- choose_resource(resources, dataset, resource)

  query <- !is.null(select) || !is.null(where) || !is.null(limit)
  if (query && !chosen$queryable) {
    cli::cli_abort(
      c(
        "Resource {.val {chosen$id}} isn't in the Portal's DataStore, so it can't be filtered with {.arg select}, {.arg where} or {.arg limit}.",
        "i" = "Leave them out to download the whole file, or pick a queryable Resource from {.code mtl_resources(\"{dataset}\")}."
      ),
      class = "montrealR_not_queryable"
    )
  }

  request <- list(
    resource = chosen$id,
    last_modified = chosen$last_modified,
    select = select,
    where = where,
    limit = limit
  )
  fetch <- if (query) {
    function() fetch_datastore(chosen, select = select, where = where, limit = limit)
  } else {
    function() fetch_file(chosen)
  }
  result <- with_cache(request, fetch, refresh = refresh)
  if (as_sf) {
    result <- as_sf_points(result, coords = coords, crs = crs)
  }
  result
}

check_limit <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (!is.numeric(x) || length(x) != 1 || is.na(x) || x < 1 || x != trunc(x)) {
    cli::cli_abort("{.arg {arg}} must be a single positive whole number.", call = call)
  }
}

choose_resource <- function(resources, dataset, resource,
                            call = rlang::caller_env()) {
  readable <- resources[resources$readable, ]

  if (is.null(resource)) {
    if (nrow(readable) == 1) {
      return(readable[1, ])
    }
    if (nrow(readable) == 0) {
      cli::cli_abort(
        c(
          "Dataset {.val {dataset}} has no Resource montrealR can read yet.",
          "i" = "montrealR reads {.field CSV} and {.field GeoJSON}; see {.code mtl_resources(\"{dataset}\")} for download links."
        ),
        class = "montrealR_no_readable_resource",
        call = call
      )
    }
    cli::cli_abort(
      c(
        "Dataset {.val {dataset}} has {nrow(readable)} readable Resources; choose one with {.arg resource}:",
        describe_resources(readable)
      ),
      class = "montrealR_ambiguous_resource",
      call = call
    )
  }

  check_string(resource, call = call)
  match <- resources[resources$id == resource, ]
  if (nrow(match) == 0) {
    cli::cli_abort(
      c(
        "Dataset {.val {dataset}} has no Resource {.val {resource}}.",
        "i" = "Readable Resources:",
        describe_resources(readable)
      ),
      class = "montrealR_unknown_resource",
      call = call
    )
  }
  if (!match$readable) {
    cli::cli_abort(
      c(
        "montrealR can't read {.field {match$format}} Resources yet.",
        "i" = "Download it from {.url {match$url}}."
      ),
      class = "montrealR_unreadable_resource",
      call = call
    )
  }
  match[1, ]
}

describe_resources <- function(res) {
  size <- vapply(res$size, format_bytes, character(1))
  size <- ifelse(nzchar(size), paste0(", ", size), "")
  queryable <- ifelse(res$queryable, ", queryable", "")
  title <- gsub("([{}])", "\\1\\1", res$title)
  rlang::set_names(
    sprintf("{.val %s}: %s (%s%s%s)", res$id, title, res$format, size, queryable),
    rep("*", nrow(res))
  )
}
