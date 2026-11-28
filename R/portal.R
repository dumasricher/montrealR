# Low-level access to the Portal's CKAN action API.
#
# Everything that touches the network goes through `portal_action()` or
# `portal_download()`, so tests can mock these two functions.

portal_url <- function() {
  getOption("montrealR.portal_url", "https://donnees.montreal.ca")
}

portal_request <- function(url) {
  httr2::request(url) |>
    httr2::req_user_agent("montrealR (https://github.com/dumasricher/montrealR)") |>
    httr2::req_retry(max_tries = 3) |>
    # CKAN reports errors as JSON with a 4xx status; let us read the body.
    httr2::req_error(is_error = function(resp) FALSE)
}

#' Call a CKAN action and return its `result`
#'
#' @param action CKAN action name, e.g. `"package_show"`.
#' @param query Named list sent as URL query parameters (GET).
#' @param body Named list sent as a JSON body (POST). Used for SQL queries,
#'   which can be too long for a URL.
#' @noRd
portal_action <- function(action, query = list(), body = NULL) {
  req <- portal_request(paste0(portal_url(), "/api/3/action/", action))
  req <- httr2::req_url_query(req, !!!query)
  if (!is.null(body)) {
    req <- httr2::req_body_json(req, body)
  }
  resp <- httr2::req_perform(req)
  parse_portal_response(httr2::resp_body_string(resp), action)
}

parse_portal_response <- function(text, action) {
  parsed <- tryCatch(
    jsonlite::fromJSON(text, simplifyVector = TRUE),
    error = function(e) {
      cli::cli_abort(
        "The Portal returned a response that isn't JSON for {.val {action}}.",
        class = "montrealR_portal_error",
        call = NULL
      )
    }
  )
  if (!isTRUE(parsed$success)) {
    portal_abort(parsed$error, action)
  }
  parsed$result
}

portal_abort <- function(error, action) {
  type <- error[["__type"]] %||% "Error"
  details <- error[setdiff(names(error), c("__type", "info"))]
  # Error details are either a string or a list of strings; keep the first
  # line of each, without the database driver prefix.
  lines <- vapply(details, function(x) {
    first <- strsplit(as.character(x[[1]]), "\n", fixed = TRUE)[[1]][[1]]
    sub("^\\([^)]*\\)\\s*", "", first)
  }, character(1))
  cli::cli_abort(
    c(
      "The Portal refused the {.val {action}} request ({type}).",
      rlang::set_names(lines, rep("x", length(lines)))
    ),
    class = c(
      if (identical(type, "Not Found Error")) "montrealR_not_found",
      "montrealR_portal_error"
    ),
    call = NULL
  )
}

#' Download a file to `path`
#' @noRd
portal_download <- function(url, path) {
  resp <- portal_request(url) |>
    httr2::req_perform(path = path)
  if (httr2::resp_is_error(resp)) {
    cli::cli_abort(
      "Downloading {.url {url}} failed (HTTP {httr2::resp_status(resp)}).",
      class = "montrealR_portal_error",
      call = NULL
    )
  }
  invisible(path)
}
