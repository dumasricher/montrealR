# filtering a Resource that isn't queryable is an error

    Code
      mtl_get("permis-construction", resource = geojson_id, where = "1=1")
    Condition
      Error in `mtl_get()`:
      ! Resource "311f92e1-224f-43e5-83d3-f578ba23d104" isn't in the Portal's DataStore, so it can't be filtered with `select`, `where` or `limit`.
      i Leave them out to download the whole file, or pick a queryable Resource from `mtl_resources("permis-construction")`.

