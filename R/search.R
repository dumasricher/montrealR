# Discovery: search the Portal's Datasets and build a Catalog of every
# Resource. Both go through CKAN's `package_search`, which returns each
# Dataset with its full Resource list.

#' Search the Portal's Datasets
#'
#' Finds Datasets by keyword, Theme or Organisation. Each row's `dataset`
#' is the short name to pass to [mtl_resources()] or [mtl_get()]. With no
#' arguments, every Dataset on the Portal is returned.
#'
#' Metadata is in French and never translated, so search with French
#' keywords (`"arbres"`, not `"trees"`). Accents are optional: `"velo"`
#' finds the same Datasets as `"vélo"`.
#'
#' Results always reflect the Portal right now: searches aren't cached.
#'
#' @param query Keywords to look for in the Datasets' Metadata, e.g.
#'   `"permis construction"`. With several words, Datasets must match all
#'   of them.
#' @param theme Only Datasets under this Theme (the Portal's subject
#'   categories), by its short name, e.g. `"transport"` or `"sante"`.
#' @param organisation Only Datasets published by this Organisation, by its
#'   short name, e.g. `"ville-de-montreal"`, `"bixi"` or
#'   `"societe-de-transport-de-montreal"`.
#'
#' @details
#' An unknown `theme` or `organisation` is an error that lists the valid
#' short names. Several arguments are combined: Datasets must match them
#' all.
#'
#' @return A tibble with one row per Dataset and the columns:
#'   * `dataset`: the Dataset's short name.
#'   * `title`: its title on the Portal.
#'   * `organisation`: who publishes it.
#'   * `themes`: a list of the Themes it is classified under.
#'   * `n_resources`: how many Resources it has.
#'   * `formats`: a list of the distinct formats of its Resources.
#'   * `any_queryable`: whether at least one Resource is in the DataStore.
#'   * `last_modified`: when the Dataset last changed.
#'   * `url`: its page on the Portal, with its documentation and license.
#'
#'   A search with no match returns a tibble with no rows and these columns.
#' @seealso [mtl_catalog()] to filter every Resource at once.
#' @export
#' @examplesIf interactive()
#' # Accents are optional
#' mtl_search("velo")
#'
#' # Everything the STM publishes about transport
#' mtl_search(theme = "transport", organisation = "societe-de-transport-de-montreal")
#'
#' # From a search result to data
#' found <- mtl_search("permis construction")
#' found$dataset[[1]]
#' mtl_resources(found$dataset[[1]])
mtl_search <- function(query = NULL, theme = NULL, organisation = NULL) {
  if (!is.null(query)) check_string(query)
  if (!is.null(theme)) {
    check_string(theme)
    check_choice(theme, portal_action("group_list"), "a Theme", "montrealR_unknown_theme")
  }
  if (!is.null(organisation)) {
    check_string(organisation)
    check_choice(organisation, portal_action("organization_list"), "an Organisation",
                 "montrealR_unknown_organisation")
  }
  fq <- c(
    if (!is.null(theme)) paste0("groups:", theme),
    if (!is.null(organisation)) paste0("organization:", organisation)
  )
  datasets <- search_datasets(q = query, fq = if (length(fq)) paste(fq, collapse = " AND "))
  resources <- datasets$resources
  datasets$n_resources <- vapply(resources, nrow, integer(1))
  datasets$formats <- lapply(resources, function(r) unique(r$format))
  datasets$any_queryable <- vapply(resources, function(r) any(r$queryable), logical(1))
  datasets[c("dataset", "title", "organisation", "themes", "n_resources",
             "formats", "any_queryable", "last_modified", "url")]
}

# The Portal returns at most this many Datasets per `package_search`.
search_page_size <- function() {
  getOption("montrealR.search_page_size", 1000L)
}

#' Every Dataset matching a search, with its Resources
#'
#' Pages through `package_search` until every match is fetched.
#' @return `datasets_tibble()`, one row per Dataset.
#' @noRd
search_datasets <- function(q = NULL, fq = NULL) {
  rows <- search_page_size()
  pages <- list()
  start <- 0
  repeat {
    query <- list(q = q, fq = fq, rows = rows, start = start,
                  # A stable order, so pages neither overlap nor skip Datasets.
                  sort = "score desc, name asc")
    result <- portal_action("package_search", query = query)
    page <- datasets_tibble(result$results)
    pages[[length(pages) + 1]] <- page
    start <- start + nrow(page)
    if (nrow(page) < rows || start >= result$count) break
  }
  bind_rows(pages)
}

#' Describe each Dataset of a `package_search` result
#'
#' The Dataset columns shared by [mtl_search()] and [mtl_catalog()], plus
#' `resources`: a list of `resources_tibble()`s.
#' @noRd
datasets_tibble <- function(packages) {
  n <- NROW(packages)
  name <- as.character(packages$name %||% character())
  org <- packages$organization
  tibble::tibble(
    dataset = name,
    title = as.character(packages$title %||% character()),
    organisation = if (is.data.frame(org)) as.character(org$title) else rep(NA_character_, n),
    themes = lapply(packages$groups %||% list(), function(g) as.character(g$title %||% character())),
    last_modified = parse_portal_time(packages$metadata_modified %||% character()),
    url = if (n > 0) paste0(portal_url(), "/dataset/", name) else character(),
    resources = lapply(packages$resources %||% list(), resources_tibble)
  )
}

# Stack tibbles with the same columns, keeping list-columns and classes.
bind_rows <- function(dfs) {
  cols <- rlang::set_names(names(dfs[[1]]))
  tibble::as_tibble(lapply(cols, function(col) do.call(c, lapply(dfs, `[[`, col))))
}

check_choice <- function(x, choices, what, class, arg = rlang::caller_arg(x),
                         call = rlang::caller_env()) {
  if (x %in% choices) {
    return(invisible(x))
  }
  cli::cli_abort(
    c(
      "{.val {x}} isn't {what} on the Portal.",
      "i" = "{.arg {arg}} must be one of {.or {.val {choices}}}."
    ),
    class = class,
    call = call
  )
}

#' A Catalog of every Resource on the Portal
#'
#' One tibble with every Resource of every Dataset currently on the Portal,
#' to filter with dplyr or base R, e.g. every queryable CSV updated this
#' year. It is built from the Portal itself, never from a copy shipped with
#' montrealR, and its Metadata is never translated.
#'
#' @section Caching:
#' Building the Catalog takes a few seconds, so it is cached on disk and
#' rebuilt automatically once a day. Use `refresh = TRUE` to rebuild it now,
#' or [mtl_clear_cache()] to empty the cache.
#'
#' @param refresh If `TRUE`, ignore the cache and rebuild the Catalog from
#'   the Portal.
#'
#' @return A tibble with one row per Resource and the columns:
#'   * `dataset`: the Dataset's short name, to pass to [mtl_get()].
#'   * `dataset_title`: the Dataset's title on the Portal.
#'   * `organisation`: who publishes the Dataset.
#'   * `themes`: a list of the Themes the Dataset is classified under.
#'
#'   followed by exactly the columns of [mtl_resources()]: `id`, `title`,
#'   `format`, `size`, `readable`, `queryable`, `last_modified` and `url`.
#' @seealso [mtl_search()] to find Datasets by keyword.
#' @export
#' @examplesIf interactive()
#' catalog <- mtl_catalog()
#'
#' # Every Resource montrealR can filter on the Portal, updated this year
#' this_year <- format(Sys.Date(), "%Y")
#' recent <- catalog[catalog$queryable &
#'   format(catalog$last_modified, "%Y") == this_year, ]
#' recent[, c("dataset", "title", "format")]
#'
#' # Import one of them
#' mtl_get(recent$dataset[[1]], resource = recent$id[[1]], limit = 100)
mtl_catalog <- function(refresh = FALSE) {
  if (!rlang::is_bool(refresh)) cli::cli_abort("{.arg refresh} must be `TRUE` or `FALSE`.")
  # Keyed on the date, so the Catalog is rebuilt at least daily.
  request <- list(catalog = portal_url(), date = today())
  with_cache(request, fetch_catalog, refresh = refresh)
}

today <- function() Sys.Date()

fetch_catalog <- function() {
  cli::cli_inform("Downloading the Catalog of every Dataset from the Portal.")
  datasets <- search_datasets()
  # One row per Resource; the empty template keeps the columns when the
  # Portal has no Dataset at all.
  resources <- bind_rows(c(list(resources_tibble(list())), datasets$resources))
  dataset_row <- rep(seq_len(nrow(datasets)), vapply(datasets$resources, nrow, integer(1)))
  tibble::tibble(
    dataset = datasets$dataset[dataset_row],
    dataset_title = datasets$title[dataset_row],
    organisation = datasets$organisation[dataset_row],
    themes = datasets$themes[dataset_row],
    !!!resources
  )
}
