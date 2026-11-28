#' Import a Resource from the Portal
#'
#' Fetches one Resource of a Dataset and returns it ready to use: a tibble
#' for CSV, an `sf` object for GeoJSON. Results are cached on disk, so
#' running the same call again is instant; use `refresh = TRUE` to fetch a
#' fresh copy (some Datasets, like real-time air quality, change often).
#'
#' @param dataset The Dataset's short name, as it appears in its Portal URL:
#'   `"permis-construction"` for
#'   <https://donnees.montreal.ca/dataset/permis-construction>.
#' @param resource The `id` of the Resource to import, from
#'   [mtl_resources()]. Can be left out when the Dataset has only one
#'   Resource mtlR can read.
#' @param refresh If `TRUE`, ignore the cache and fetch from the Portal.
#'
#' @return A tibble, or an `sf` object for GeoJSON Resources. Column names
#'   and values are exactly as the City publishes them.
#' @seealso [mtl_resources()] to find Resource ids, [mtl_clear_cache()].
#' @export
#' @examplesIf interactive()
#' # Summary statistics on building permits (small CSV)
#' mtl_get("permis-construction", resource = "6f875764-9353-43ee-9b7e-0a6abb647c7c")
mtl_get <- function(dataset, resource = NULL, refresh = FALSE) {
  check_string(dataset)
  resources <- mtl_resources(dataset)
  chosen <- choose_resource(resources, dataset, resource)

  request <- list(resource = chosen$id, last_modified = chosen$last_modified)
  with_cache(request, function() fetch_file(chosen), refresh = refresh)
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
          "Dataset {.val {dataset}} has no Resource mtlR can read yet.",
          "i" = "mtlR reads {.field CSV} and {.field GeoJSON}; see {.code mtl_resources(\"{dataset}\")} for download links."
        ),
        class = "mtlR_no_readable_resource",
        call = call
      )
    }
    cli::cli_abort(
      c(
        "Dataset {.val {dataset}} has {nrow(readable)} readable Resources; choose one with {.arg resource}:",
        describe_resources(readable)
      ),
      class = "mtlR_ambiguous_resource",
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
      class = "mtlR_unknown_resource",
      call = call
    )
  }
  if (!match$readable) {
    cli::cli_abort(
      c(
        "mtlR can't read {.field {match$format}} Resources yet.",
        "i" = "Download it from {.url {match$url}}."
      ),
      class = "mtlR_unreadable_resource",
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
