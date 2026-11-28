test_that("coordinate columns are found by their usual names", {
  expect_equal(find_coordinates(c("id", "longitude", "latitude")), c("longitude", "latitude"))
  expect_equal(find_coordinates(c("LAT", "LONG")), c("LONG", "LAT"))
  expect_equal(find_coordinates(c("lng", "lat")), c("lng", "lat"))
  expect_snapshot(find_coordinates(c("x", "y")), error = TRUE)
})

test_that("as_sf_points() builds WGS 84 points and keeps rows without coordinates", {
  skip_if_not_installed("sf")
  df <- tibble::tibble(id = 1:3, longitude = c(-73.6, NA, -73.5), latitude = c(45.5, NA, 45.4))
  out <- as_sf_points(df)
  expect_s3_class(out, "sf")
  expect_equal(nrow(out), 3)
  expect_equal(sf::st_crs(out)$epsg, 4326L)
  expect_false("longitude" %in% names(out))
  expect_true(sf::st_is_empty(out)[[2]])
})

test_that("custom coordinate columns and CRS are honoured", {
  skip_if_not_installed("sf")
  df <- tibble::tibble(loc_x = c(276245.98), loc_y = c(5040656.29))
  out <- as_sf_points(df, coords = c("loc_x", "loc_y"), crs = 32188)
  expect_equal(sf::st_crs(out)$epsg, 32188L)
  expect_error(as_sf_points(df, coords = c("a", "b")), "not found")
})

test_that("mtl_get(as_sf = TRUE) returns points", {
  skip_if_not_installed("sf")
  local_mock_portal(actions = list(
    package_show = permis_package,
    datastore_search_sql = function(query, body) {
      rows <- data.frame(id_permis = "1", longitude = "-73.86", latitude = "45.50")
      list(records = rows, fields = data.frame(id = names(rows)))
    }
  ))
  out <- suppressMessages(mtl_get(
    "permis-construction", resource = "5232a72d-235a-48eb-ae20-bb9d501300ad",
    select = "id_permis, longitude, latitude", as_sf = TRUE
  ))
  expect_s3_class(out, "sf")
  expect_equal(unname(sf::st_coordinates(out)[1, ]), c(-73.86, 45.50))
})
