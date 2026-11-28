# The query path: run SQL against the Portal's DataStore so only the rows
# and columns asked for are transferred. See docs/adr/0001-datastore-first.md.

# The Portal returns at most this many rows per request.
page_size <- function() {
  getOption("montrealR.page_size", 32000L)
}

fetch_datastore <- function(resource, select = NULL, where = NULL, limit = NULL) {
  id <- resource$id
  columns <- select %||% quote_columns(datastore_columns(id))

  cli::cli_inform("Querying {.val {resource$title}} on the Portal.")

  # Keep the file's row order (and a stable order to page through) by
  # sorting on the DataStore's row id. That isn't valid SQL for aggregate,
  # DISTINCT or already-ordered queries, so those run unordered; they're
  # almost always small enough for one page.
  n <- min(page_size(), limit %||% Inf)
  order <- TRUE
  first <- tryCatch(
    run_sql(build_sql(id, columns, where, n, offset = 0, order = TRUE)),
    montrealR_portal_error = function(e) NULL
  )
  if (is.null(first)) {
    order <- FALSE
    first <- run_sql(build_sql(id, columns, where, n, offset = 0, order = FALSE))
  }
  if (nrow(first) < n) {
    return(finish_records(first, select))
  }

  pages <- list(first)
  offset <- nrow(first)

  repeat {
    n <- min(page_size(), (limit %||% Inf) - offset)
    if (n <= 0) break
    cli::cli_inform(c(" " = "Fetching rows {offset + 1} to {offset + n}."))
    page <- run_sql(build_sql(id, columns, where, n, offset = offset, order = order))
    pages[[length(pages) + 1]] <- page
    offset <- offset + nrow(page)
    if (nrow(page) < n) break
  }
  finish_records(do.call(rbind, pages), select)
}

datastore_columns <- function(id) {
  result <- portal_action("datastore_search", query = list(resource_id = id, limit = 0))
  setdiff(result$fields$id, c("_id", "_full_text"))
}

quote_columns <- function(columns) {
  paste0('"', gsub('"', '""', columns, fixed = TRUE), '"', collapse = ", ")
}

build_sql <- function(id, columns, where, limit, offset, order) {
  paste0(
    "SELECT ", columns,
    ' FROM "', id, '"',
    if (!is.null(where)) paste0(" WHERE ", where),
    if (order) ' ORDER BY "_id"',
    " LIMIT ", format(limit, scientific = FALSE),
    if (offset > 0) paste0(" OFFSET ", format(offset, scientific = FALSE))
  )
}

run_sql <- function(sql) {
  result <- portal_action("datastore_search_sql", body = list(sql = sql))
  if (isTRUE(result$records_truncated)) {
    cli::cli_abort(
      c(
        "The Portal cut the result short.",
        "i" = "Set a smaller {.code options(montrealR.page_size = )} (currently {page_size()})."
      ),
      call = NULL
    )
  }
  records_to_df(result$records, result$fields$id)
}

records_to_df <- function(records, columns) {
  if (length(records) == 0) {
    df <- as.data.frame(
      rlang::set_names(rep(list(character()), length(columns)), columns),
      check.names = FALSE
    )
    return(df)
  }
  df <- as.data.frame(records, check.names = FALSE)
  # JSON nulls in a whole column come back as logical NA; the file path
  # would read them as text.
  for (col in names(df)) {
    if (is.logical(df[[col]]) && all(is.na(df[[col]]))) {
      df[[col]] <- as.character(df[[col]])
    }
  }
  df[intersect(columns, names(df))]
}

finish_records <- function(df, select) {
  drop <- c("_full_text", if (is.null(select) || trimws(select) == "*") "_id")
  df <- df[setdiff(names(df), drop)]
  parse_types(df)
}
