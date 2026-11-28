test_that("mtl_resources() describes every Resource of a Dataset", {
  calls <- local_mock_portal(actions = list(package_show = permis_package))
  res <- mtl_resources("permis-construction")

  expect_s3_class(res, "tbl_df")
  expect_named(res, c("id", "title", "format", "size", "readable",
                      "queryable", "last_modified", "url"))
  expect_equal(nrow(res), 5)
  expect_equal(res$readable, c(FALSE, TRUE, TRUE, FALSE, TRUE))
  expect_equal(res$queryable, c(FALSE, TRUE, FALSE, FALSE, TRUE))
  expect_s3_class(res$last_modified, "POSIXct")
  expect_equal(calls$actions[[1]]$query, list(id = "permis-construction"))
})

test_that("an unknown Dataset gives a helpful error", {
  local_mock_portal(actions = list(package_show = function(query, body) {
    portal_abort(list(`__type` = "Not Found Error", message = "Indisponible"), "package_show")
  }))
  expect_snapshot(mtl_resources("nope"), error = TRUE)
})

test_that("dataset must be a string", {
  expect_error(mtl_resources(3), "single, non-empty string")
  expect_error(mtl_resources(""), "single, non-empty string")
})
