test_that("successful responses return the result", {
  text <- '{"success": true, "result": {"a": 1}}'
  expect_equal(parse_portal_response(text, "x"), list(a = 1))
})

test_that("not-found errors get their own class", {
  text <- '{"success": false, "error": {"__type": "Not Found Error", "message": "Indisponible"}}'
  expect_error(parse_portal_response(text, "package_show"), class = "montrealR_not_found")
})

test_that("SQL errors keep only the useful first line", {
  text <- '{"success": false, "error": {"__type": "Validation Error",
    "query": ["(psycopg2.errors.UndefinedColumn) column \\"nocol\\" does not exist\\nLINE 1: ..."],
    "info": {"statement": ["SELECT nocol"]}}}'
  expect_snapshot(parse_portal_response(text, "datastore_search_sql"), error = TRUE)
})

test_that("non-JSON responses are reported", {
  expect_error(parse_portal_response("<html>", "x"), class = "montrealR_portal_error")
})
