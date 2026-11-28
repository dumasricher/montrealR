# Column type parsing shared by every fetch path, so a Resource gives the same
# tibble whether it was downloaded as a file or queried from the DataStore
# (which returns every column as text).

parse_types <- function(df) {
  chr <- vapply(df, is.character, logical(1))
  if (!any(chr)) {
    return(tibble::as_tibble(df))
  }
  # Codes like "03" (station ids, postal-ish codes) would lose their leading
  # zero if guessed as numbers, so they stay text.
  keep_text <- names(df)[chr][vapply(df[chr], has_leading_zero, logical(1))]
  spec <- do.call(
    readr::cols,
    c(
      rlang::set_names(
        rep(list(readr::col_character()), length(keep_text)),
        keep_text
      ),
      list(.default = readr::col_guess())
    )
  )
  df <- readr::type_convert(df, col_types = spec, na = c("", "NA"))
  tibble::as_tibble(df)
}

has_leading_zero <- function(x) {
  any(grepl("^0[0-9]", x), na.rm = TRUE)
}
