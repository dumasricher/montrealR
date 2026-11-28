# Turning coordinate columns into an sf object, so a queried CSV can be
# mapped without downloading the (much larger) GeoJSON.

coordinate_pairs <- list(
  c("longitude", "latitude"),
  c("long", "lat"),
  c("lon", "lat"),
  c("lng", "lat")
)

as_sf_points <- function(df, coords = NULL, crs = 4326, call = rlang::caller_env()) {
  if (inherits(df, "sf")) {
    return(df)
  }
  check_sf("use `as_sf = TRUE`", call = call)
  coords <- coords %||% find_coordinates(names(df), call = call)
  missing <- setdiff(coords, names(df))
  if (length(missing) > 0) {
    cli::cli_abort(
      c(
        "Coordinate columns not found: {.field {missing}}.",
        "i" = "The result has {.field {names(df)}}."
      ),
      call = call
    )
  }
  for (col in coords) {
    df[[col]] <- suppressWarnings(as.numeric(df[[col]]))
  }
  sf::st_as_sf(df, coords = coords, crs = crs, na.fail = FALSE, remove = TRUE)
}

find_coordinates <- function(columns, call = rlang::caller_env()) {
  lower <- tolower(columns)
  for (pair in coordinate_pairs) {
    if (all(pair %in% lower)) {
      return(columns[match(pair, lower)])
    }
  }
  cli::cli_abort(
    c(
      "Can't tell which columns hold the coordinates.",
      "i" = "Name them with {.arg coords}, e.g. {.code coords = c(\"x\", \"y\")}. Available columns: {.field {columns}}."
    ),
    call = call
  )
}
