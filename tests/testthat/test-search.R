search_columns <- c("dataset", "title", "organisation", "themes", "n_resources",
                    "formats", "any_queryable", "last_modified", "url")

test_that("mtl_search() describes each matching Dataset", {
  local_mock_portal(actions = list(package_search = permis_search))
  out <- mtl_search("permis construction")

  expect_s3_class(out, "tbl_df")
  expect_named(out, search_columns)
  expect_equal(out$dataset, c("permis-construction",
                              "mesure-harmonisee-delais-delivrance-permis",
                              "ententes-reglement-metropole-mixte"))
  expect_equal(out$title[[1]], "Permis de construction, transformation et démolition")
  expect_equal(out$organisation, rep("Ville de Montréal", 3))
  expect_equal(out$themes, list("Infrastructures", character(), "Politiques sociales"))
  expect_equal(out$n_resources, c(5L, 1L, 3L))
  expect_equal(out$formats[[1]], c("WEB", "CSV", "GeoJSON", "SHP"))
  expect_equal(out$any_queryable, c(TRUE, TRUE, TRUE))
  expect_equal(out$last_modified[[1]], as.POSIXct("2026-11-26 06:22:34", tz = "UTC"))
  expect_equal(out$url[[1]], "https://donnees.montreal.ca/dataset/permis-construction")
})

test_that("a search with no match returns an empty tibble with the usual columns", {
  local_mock_portal(actions = list(package_search = empty_search))
  out <- mtl_search("zzzqqqxxx")
  expect_named(out, search_columns)
  expect_equal(nrow(out), 0)
  expect_type(out$themes, "list")
  expect_type(out$n_resources, "integer")
  expect_type(out$any_queryable, "logical")
  expect_s3_class(out$last_modified, "POSIXct")
  expect_type(out$url, "character")
})

test_that("keywords, Theme and Organisation become the Portal's q and fq", {
  calls <- local_search_portal()
  mtl_search()
  mtl_search("permis construction")
  mtl_search(theme = "transport")
  mtl_search(organisation = "bixi")
  mtl_search("velo", theme = "transport", organisation = "bixi")
  mtl_search(organisation = "societe-de-transport-de-montreal")

  q <- search_queries(calls)
  expect_null(q[[1]]$q)
  expect_null(q[[1]]$fq)
  expect_equal(q[[2]]$q, "permis construction")
  expect_null(q[[2]]$fq)
  expect_equal(q[[3]]$fq, "groups:transport")
  expect_null(q[[3]]$q)
  expect_equal(q[[4]]$fq, "organization:bixi")
  expect_equal(q[[5]]$q, "velo")
  expect_equal(q[[5]]$fq, "groups:transport AND organization:bixi")
  expect_equal(q[[6]]$fq, "organization:societe-de-transport-de-montreal")
})

test_that("an unknown Theme or Organisation lists the valid ones", {
  calls <- local_search_portal()
  expect_snapshot(mtl_search(theme = "transports"), error = TRUE)
  expect_snapshot(mtl_search(organisation = "stm"), error = TRUE)
  expect_error(mtl_search(theme = "nope"), class = "montrealR_unknown_theme")
  expect_error(mtl_search(organisation = "nope"), class = "montrealR_unknown_organisation")
  expect_length(search_queries(calls), 0)
})

test_that("search arguments are validated", {
  expect_error(mtl_search(3), "single, non-empty string")
  expect_error(mtl_search(theme = c("transport", "sante")), "single, non-empty string")
})

test_that("every match is returned, however many pages it takes", {
  withr::local_options(montrealR.search_page_size = 2)
  calls <- local_search_portal()
  out <- mtl_search("permis construction")
  expect_equal(out$dataset, c("permis-construction",
                              "mesure-harmonisee-delais-delivrance-permis",
                              "ententes-reglement-metropole-mixte"))
  q <- search_queries(calls)
  expect_length(q, 2)
  expect_equal(vapply(q, function(x) as.integer(x$start), integer(1)), c(0L, 2L))
  expect_equal(vapply(q, function(x) as.integer(x$rows), integer(1)), c(2L, 2L))
  # A stable order, so pages neither overlap nor skip Datasets
  expect_equal(q[[1]]$sort, "score desc, name asc")
})
