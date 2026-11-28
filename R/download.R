# The download path: fetch the whole file and read it.

fetch_file <- function(resource) {
  ext <- tolower(resource$format)
  path <- tempfile(fileext = paste0(".", ext))
  on.exit(unlink(path), add = TRUE)

  size <- format_bytes(resource$size)
  size <- if (nzchar(size)) paste0(" (", size, ")") else ""
  cli::cli_inform("Downloading {.val {resource$title}}{size} from the Portal.")
  portal_download(resource$url, path)

  switch(
    toupper(resource$format),
    CSV = read_csv_resource(path),
    GEOJSON = read_geojson_resource(path)
  )
}

read_csv_resource <- function(path) {
  # Read everything as text, then use the same type guessing as the
  # DataStore path.
  df <- readr::read_csv(
    path,
    col_types = readr::cols(.default = readr::col_character()),
    na = character(),
    progress = FALSE
  )
  parse_types(df)
}

read_geojson_resource <- function(path) {
  check_sf("read GeoJSON Resources")
  sf::st_read(path, quiet = TRUE, stringsAsFactors = FALSE)
}

check_sf <- function(why, call = rlang::caller_env()) {
  rlang::check_installed("sf", reason = paste0("to ", why, "."), call = call)
}

format_bytes <- function(x) {
  if (is.na(x)) {
    return("")
  }
  units <- c("B", "KB", "MB", "GB")
  i <- max(1, min(length(units), floor(log(x, 1000)) + 1))
  paste(format(round(x / 1000^(i - 1), if (i == 1) 0 else 1), nsmall = 0), units[[i]])
}
