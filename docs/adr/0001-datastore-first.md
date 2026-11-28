# Query the DataStore when possible, download the file otherwise

Montreal's Portal (CKAN) only loads some Resources into the DataStore (≈950 of ≈2,750, almost all CSV), and many Resources are large (e.g. `permis-construction` CSV ≈190 MB, GeoJSON ≈440 MB). We fetch through the DataStore's SQL endpoint when the user filters or selects (`where`/`select`), so only the needed rows travel, and fall back to downloading the whole file for Resources that aren't in the DataStore. Asking to filter a Resource that isn't in the DataStore is an error rather than a silent full download, and both paths return the same column types, so callers never need to know which path ran.

## Consequences

- Two fetch paths must be kept consistent: DataStore returns every column as text, so types are re-parsed client-side to match reading the file.
- The DataStore caps a request at 32,000 rows; larger results are paginated transparently.
