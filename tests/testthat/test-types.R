test_that("parse_types() guesses numbers, dates and missing values", {
  df <- data.frame(
    n = c("1", "2", NA), x = c("1.5", "", "3"), d = c("2024-01-02", "2024-02-03", ""),
    s = c("a", "b", "c")
  )
  out <- parse_types(df)
  expect_s3_class(out, "tbl_df")
  expect_type(out$n, "double")
  expect_equal(out$x, c(1.5, NA, 3))
  expect_s3_class(out$d, "Date")
  expect_type(out$s, "character")
})

test_that("codes with leading zeros stay text", {
  out <- parse_types(data.frame(station = c("03", "17", "101")))
  expect_equal(out$station, c("03", "17", "101"))
})

test_that("non-character columns are left alone", {
  out <- parse_types(data.frame(count = c(56L, 112L)))
  expect_identical(out$count, c(56L, 112L))
})
