stats_id <- "6f875764-9353-43ee-9b7e-0a6abb647c7c"
csv_id <- "5232a72d-235a-48eb-ae20-bb9d501300ad"
geojson_id <- "311f92e1-224f-43e5-83d3-f578ba23d104"

# A fake DataStore holding `table` (all text, like the Portal's), honouring
# LIMIT and OFFSET in the SQL it receives.
fake_datastore <- function(table, reject_order = FALSE) {
  table <- data.frame(`_id` = seq_len(nrow(table)), table, check.names = FALSE)
  list(
    package_show = permis_package,
    datastore_search = function(query, body) {
      list(fields = data.frame(id = c("_id", names(table)[-1]), type = "text"))
    },
    datastore_search_sql = function(query, body) {
      sql <- body$sql
      if (reject_order && grepl("ORDER BY", sql)) {
        portal_abort(list(`__type` = "Validation Error", query = "syntax error"), "datastore_search_sql")
      }
      lim <- as.integer(sub(".* LIMIT (\\d+).*", "\\1", sql))
      off <- if (grepl("OFFSET", sql)) as.integer(sub(".* OFFSET (\\d+).*", "\\1", sql)) else 0L
      rows <- table[seq_len(nrow(table)) > off, , drop = FALSE]
      rows <- utils::head(rows, lim)
      list(
        records = rows,
        fields = data.frame(id = names(rows), type = "text")
      )
    }
  )
}

stats_table <- function() {
  readr::read_csv(fixture_path("statistiques.csv"),
                  col_types = readr::cols(.default = "c"), na = character())
}

sql_calls <- function(calls) {
  sql <- vapply(calls$actions, function(x) x$body$sql %||% NA_character_, character(1))
  sql[!is.na(sql)]
}

test_that("where/select/limit query the DataStore instead of downloading", {
  calls <- local_mock_portal(actions = fake_datastore(stats_table()))
  out <- suppressMessages(
    mtl_get("permis-construction", resource = stats_id,
            select = "annee", where = "annee = '1990'", limit = 10)
  )
  expect_length(calls$downloads, 0)
  expect_equal(
    sql_calls(calls),
    sprintf("SELECT annee FROM \"%s\" WHERE annee = '1990' ORDER BY \"_id\" LIMIT 10", stats_id)
  )
  expect_s3_class(out, "tbl_df")
})

test_that("a query returns the same tibble as reading the file", {
  local_mock_portal(actions = fake_datastore(stats_table()))
  queried <- suppressMessages(mtl_get("permis-construction", resource = stats_id, limit = 100))
  expect_identical(queried, read_csv_resource(fixture_path("statistiques.csv")))
})

test_that("without select, every column but the internal ones is asked for", {
  calls <- local_mock_portal(actions = fake_datastore(stats_table()))
  out <- suppressMessages(mtl_get("permis-construction", resource = stats_id, where = "1=1"))
  expect_false("_id" %in% names(out))
  expect_match(sql_calls(calls)[[1]], '^SELECT "annee", "arrondissement", ')
})

test_that("large results are paged through transparently", {
  withr::local_options(montrealR.page_size = 2)
  calls <- local_mock_portal(actions = fake_datastore(stats_table()))
  out <- suppressMessages(mtl_get("permis-construction", resource = stats_id, where = "1=1"))
  expect_equal(nrow(out), 3)
  expect_equal(out$arrondissement, c("Ahuntsic - Cartierville", "Ahuntsic - Cartierville", "Verdun"))
  sql <- sql_calls(calls)
  expect_length(sql, 2)
  expect_match(sql[[2]], "LIMIT 2 OFFSET 2$")
})

test_that("limit stops paging early", {
  withr::local_options(montrealR.page_size = 2)
  calls <- local_mock_portal(actions = fake_datastore(stats_table()))
  out <- suppressMessages(mtl_get("permis-construction", resource = stats_id, limit = 2))
  expect_equal(nrow(out), 2)
  expect_length(sql_calls(calls), 1)
})

test_that("queries that can't be ordered run unordered", {
  calls <- local_mock_portal(actions = fake_datastore(stats_table(), reject_order = TRUE))
  out <- suppressMessages(
    mtl_get("permis-construction", resource = stats_id, select = "annee", where = "1=1 GROUP BY annee")
  )
  sql <- sql_calls(calls)
  expect_length(sql, 2)
  expect_false(grepl("ORDER BY", sql[[2]]))
})

test_that("empty results keep their columns", {
  df <- records_to_df(list(), c("annee", "n"))
  expect_equal(names(df), c("annee", "n"))
  expect_equal(nrow(df), 0)
})

test_that("filtering a Resource that isn't queryable is an error", {
  calls <- local_mock_portal(actions = list(package_show = permis_package))
  expect_snapshot(
    mtl_get("permis-construction", resource = geojson_id, where = "1=1"),
    error = TRUE
  )
  expect_length(calls$downloads, 0)
})

test_that("query arguments are validated", {
  expect_error(mtl_get("permis-construction", limit = 0), "positive whole number")
  expect_error(mtl_get("permis-construction", limit = 1.5), "positive whole number")
  expect_error(mtl_get("permis-construction", where = c("a", "b")), "single")
})

test_that("SQL is built with quoting and big numbers", {
  expect_equal(quote_columns(c("a", 'we"ird')), '"a", "we""ird"')
  expect_equal(
    build_sql("x", "*", NULL, 100000, 200000, order = FALSE),
    'SELECT * FROM "x" LIMIT 100000 OFFSET 200000'
  )
})
