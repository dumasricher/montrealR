fixture_path <- function(...) testthat::test_path("fixtures", ...)

read_fixture <- function(name) {
  parse_portal_response(readr::read_file(fixture_path(name)), "fixture")
}

# Replace the Portal with canned answers. `actions` maps a CKAN action name
# to a function(query, body) returning the action's `result`; `files` maps a
# download URL to a local fixture file.
local_mock_portal <- function(actions = list(), files = list(),
                              env = parent.frame()) {
  calls <- new.env()
  calls$actions <- list()
  calls$downloads <- character()
  testthat::local_mocked_bindings(
    portal_action = function(action, query = list(), body = NULL) {
      calls$actions[[length(calls$actions) + 1]] <-
        list(action = action, query = query, body = body)
      handler <- actions[[action]]
      if (is.null(handler)) stop("Unexpected Portal action: ", action)
      handler(query, body)
    },
    portal_download = function(url, path) {
      calls$downloads <- c(calls$downloads, url)
      src <- files[[url]]
      if (is.null(src)) stop("Unexpected download: ", url)
      file.copy(src, path, overwrite = TRUE)
      invisible(path)
    },
    .env = env
  )
  withr::local_options(
    montrealR.cache_dir = withr::local_tempdir(.local_envir = env),
    .local_envir = env
  )
  calls
}

permis_package <- function(query, body) {
  read_fixture("package_show-permis-construction.json")
}

# package_search honouring `rows` and `start`, over the three Datasets the
# Portal returns for "permis construction".
permis_search <- function(query, body) {
  res <- read_fixture("package_search-permis-construction.json")
  rows <- as.integer(query$rows %||% 10L)
  start <- as.integer(query$start %||% 0L)
  keep <- seq_len(nrow(res$results)) > start & seq_len(nrow(res$results)) <= start + rows
  res$results <- res$results[keep, , drop = FALSE]
  res
}

group_list <- function(query, body) read_fixture("group_list.json")
organization_list <- function(query, body) read_fixture("organization_list.json")

local_search_portal <- function(env = parent.frame()) {
  local_mock_portal(
    actions = list(package_search = permis_search, group_list = group_list,
                   organization_list = organization_list),
    env = env
  )
}

search_queries <- function(calls) {
  calls <- Filter(function(x) x$action == "package_search", calls$actions)
  lapply(calls, `[[`, "query")
}

local_catalog_portal <- function(env = parent.frame()) {
  local_mock_portal(
    actions = list(package_search = permis_search, package_show = permis_package),
    env = env
  )
}

empty_search <- function(query, body) {
  parse_portal_response('{"success": true, "result": {"count": 0, "results": []}}', "package_search")
}
