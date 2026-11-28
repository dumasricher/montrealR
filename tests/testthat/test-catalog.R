resource_columns <- c("id", "title", "format", "size", "readable",
                      "queryable", "last_modified", "url")

local_catalog_portal <- function(env = parent.frame()) {
  local_mock_portal(
    actions = list(package_search = permis_search, package_show = permis_package),
    env = env
  )
}

test_that("the Catalog lists every Resource of every Dataset", {
  local_catalog_portal()
  cat <- suppressMessages(mtl_catalog())

  expect_s3_class(cat, "tbl_df")
  expect_named(cat, c("dataset", "dataset_title", "organisation", "themes", resource_columns))
  expect_equal(nrow(cat), 5 + 1 + 3)
  expect_equal(unique(cat$dataset), c("permis-construction",
                                      "mesure-harmonisee-delais-delivrance-permis",
                                      "ententes-reglement-metropole-mixte"))
  expect_equal(cat$dataset_title[[6]], "Mesure harmonisée des délais de délivrance de permis")
  expect_equal(cat$organisation[[1]], "Ville de Montréal")
  expect_equal(cat$themes[[1]], "Infrastructures")
  expect_equal(cat$themes[[6]], character())
})

test_that("the Catalog's Resource columns are exactly mtl_resources()'s", {
  local_catalog_portal()
  cat <- suppressMessages(mtl_catalog())
  permis <- cat[cat$dataset == "permis-construction", resource_columns]
  expect_identical(permis, mtl_resources("permis-construction"))
})

test_that("the Catalog is cached for the day, unless refresh = TRUE", {
  calls <- local_catalog_portal()
  n_searches <- function() length(search_queries(calls))
  local_mocked_bindings(today = function() as.Date("2026-11-28"))

  expect_message(first <- mtl_catalog(), "Catalog")
  expect_identical(mtl_catalog(), first)
  expect_equal(n_searches(), 1)

  suppressMessages(mtl_catalog(refresh = TRUE))
  expect_equal(n_searches(), 2)

  local_mocked_bindings(today = function() as.Date("2026-11-29"))
  suppressMessages(mtl_catalog())
  expect_equal(n_searches(), 3)
})

test_that("mtl_clear_cache() also clears the Catalog", {
  calls <- local_catalog_portal()
  suppressMessages(mtl_catalog())
  suppressMessages(mtl_clear_cache())
  suppressMessages(mtl_catalog())
  expect_length(search_queries(calls), 2)
})

test_that("an empty Portal gives an empty Catalog with the usual columns", {
  local_mock_portal(actions = list(package_search = function(query, body) {
    parse_portal_response('{"success": true, "result": {"count": 0, "results": []}}', "package_search")
  }))
  cat <- suppressMessages(mtl_catalog())
  expect_named(cat, c("dataset", "dataset_title", "organisation", "themes", resource_columns))
  expect_equal(nrow(cat), 0)
  expect_s3_class(cat$last_modified, "POSIXct")
})
