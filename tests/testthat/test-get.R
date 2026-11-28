stats_id <- "6f875764-9353-43ee-9b7e-0a6abb647c7c"
stats_url <- "https://donnees.montreal.ca/dataset/d90eaf1b-2de8-43f0-923a-27a620ecdf41/resource/6f875764-9353-43ee-9b7e-0a6abb647c7c/download/statistiques-permis-de-construction.csv"

local_permis <- function(env = parent.frame()) {
  local_mock_portal(
    actions = list(package_show = permis_package),
    files = rlang::set_names(list(fixture_path("statistiques.csv")), stats_url),
    env = env
  )
}

test_that("a CSV Resource is downloaded and returned as a typed tibble", {
  local_permis()
  expect_message(out <- mtl_get("permis-construction", resource = stats_id), "Downloading")
  expect_s3_class(out, "tbl_df")
  expect_equal(nrow(out), 3)
  expect_type(out$annee, "double")
  expect_equal(out$cout_permis_emis, c(52319.5, NA, 10001.25))
  expect_equal(out$code_station, c("03", "17", NA))
  expect_equal(out$arrondissement[[3]], "Verdun")
})

test_that("results are cached until refresh = TRUE", {
  calls <- local_permis()
  first <- suppressMessages(mtl_get("permis-construction", resource = stats_id))
  second <- mtl_get("permis-construction", resource = stats_id)
  expect_identical(first, second)
  expect_length(calls$downloads, 1)

  suppressMessages(mtl_get("permis-construction", resource = stats_id, refresh = TRUE))
  expect_length(calls$downloads, 2)

  expect_message(mtl_clear_cache(), "Deleted 1 cached result")
  suppressMessages(mtl_get("permis-construction", resource = stats_id))
  expect_length(calls$downloads, 3)
})

test_that("a Dataset with several readable Resources asks which one", {
  local_permis()
  expect_snapshot(mtl_get("permis-construction"), error = TRUE)
})

test_that("unknown and unreadable Resources are explained", {
  local_permis()
  expect_error(mtl_get("permis-construction", resource = "nope"), class = "montrealR_unknown_resource")
  expect_snapshot(
    mtl_get("permis-construction", resource = "9c0569b0-1c40-4bf9-abef-add2771f3e21"),
    error = TRUE
  )
})

test_that("a Dataset with a single readable Resource needs no resource", {
  local_mock_portal(
    actions = list(package_show = function(query, body) {
      res <- read_fixture("package_show-permis-construction.json")
      res$resources <- res$resources[res$resources$id == stats_id, ]
      res
    }),
    files = rlang::set_names(list(fixture_path("statistiques.csv")), stats_url)
  )
  out <- suppressMessages(mtl_get("permis-construction"))
  expect_equal(nrow(out), 3)
})

test_that("format_bytes() is readable", {
  expect_equal(format_bytes(92562), "92.6 KB")
  expect_equal(format_bytes(187408924), "187.4 MB")
  expect_equal(format_bytes(12), "12 B")
  expect_equal(format_bytes(NA), "")
})

test_that("a GeoJSON Resource is returned as sf", {
  skip_if_not_installed("sf")
  geo_url <- "https://donnees.montreal.ca/dataset/d90eaf1b-2de8-43f0-923a-27a620ecdf41/resource/311f92e1-224f-43e5-83d3-f578ba23d104/download/permis-construction.geojson"
  local_mock_portal(
    actions = list(package_show = permis_package),
    files = rlang::set_names(list(fixture_path("points.geojson")), geo_url)
  )
  out <- suppressMessages(
    mtl_get("permis-construction", resource = "311f92e1-224f-43e5-83d3-f578ba23d104")
  )
  expect_s3_class(out, "sf")
  expect_equal(out$id_permis, c("1", "2"))
  # as_sf = TRUE on something that is already sf is a no-op
  expect_identical(
    suppressMessages(mtl_get("permis-construction", resource = "311f92e1-224f-43e5-83d3-f578ba23d104", as_sf = TRUE)),
    out
  )
})
