# Runs against the real Portal; skipped on CRAN and offline.
test_that("the Portal still answers the way montrealR expects", {
  skip_on_cran()
  skip_if_offline("donnees.montreal.ca")
  withr::local_options(montrealR.cache_dir = withr::local_tempdir())

  res <- mtl_resources("permis-construction")
  stats_id <- "6f875764-9353-43ee-9b7e-0a6abb647c7c"
  expect_true(stats_id %in% res$id)
  expect_true(res$queryable[res$id == stats_id])

  queried <- suppressMessages(mtl_get("permis-construction", resource = stats_id, limit = 5))
  downloaded <- suppressMessages(mtl_get("permis-construction", resource = stats_id))
  expect_identical(queried, downloaded[1:5, ])
})

test_that("search and the Catalog agree with mtl_resources() on the real Portal", {
  skip_on_cran()
  skip_if_offline("donnees.montreal.ca")
  withr::local_options(montrealR.cache_dir = withr::local_tempdir())

  found <- mtl_search("permis construction")
  expect_true("permis-construction" %in% found$dataset)

  # Accents are left to the Portal, and filters must actually filter (the
  # Portal silently ignores filters it can't parse).
  expect_setequal(mtl_search("velo")$dataset, mtl_search("vélo")$dataset)
  everything <- nrow(mtl_search())
  transport <- mtl_search(theme = "transport")
  expect_gt(nrow(transport), 0)
  expect_lt(nrow(transport), everything)
  stm <- mtl_search(organisation = "societe-de-transport-de-montreal")
  expect_gt(nrow(stm), 0)
  expect_lt(nrow(stm), everything)

  catalog <- suppressMessages(mtl_catalog())
  permis <- catalog[catalog$dataset == "permis-construction", ]
  expect_identical(permis[names(mtl_resources("permis-construction"))],
                   mtl_resources("permis-construction"))
})
