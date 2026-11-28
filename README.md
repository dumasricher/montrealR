# montrealR

<!-- badges: start -->
<!-- badges: end -->

montrealR brings the City of Montreal's open data ([Données ouvertes](https://donnees.montreal.ca)) into R as ready-to-use tibbles and `sf` objects. It's a thin wrapper around the Portal, in the spirit of [VancouvR](https://mountainmath.github.io/VancouvR/).

montrealR is at an early stage: it reads **CSV** and **GeoJSON** Resources from any Dataset, and it's tested on the [building permits](https://donnees.montreal.ca/dataset/permis-construction) Dataset.

## Installation

``` r
# install.packages("pak")
pak::pak("dumasricher/montrealR")
```

## How the Portal is organised

Each **Dataset** on the Portal (e.g. *Permis de construction, transformation et démolition*) groups several **Resources**: the same data as CSV, GeoJSON and Shapefile, related tables, and so on. You identify a Dataset by the short name in its URL (`donnees.montreal.ca/dataset/`**`permis-construction`**), and a Resource by its id.

``` r
library(montrealR)

mtl_resources("permis-construction")[, c("id", "format", "size", "readable", "queryable")]
#> # A tibble: 5 × 5
#>   id                                   format       size readable queryable
#>   <chr>                                <chr>       <dbl> <lgl>    <lgl>
#> 1 0e5fdc82-8e49-4279-8d82-b453fa064b8b WEB            NA FALSE    FALSE
#> 2 5232a72d-235a-48eb-ae20-bb9d501300ad CSV     187408924 TRUE     TRUE
#> 3 311f92e1-224f-43e5-83d3-f578ba23d104 GeoJSON 438207255 TRUE     FALSE
#> 4 9c0569b0-1c40-4bf9-abef-add2771f3e21 SHP      84118770 FALSE    FALSE
#> 5 6f875764-9353-43ee-9b7e-0a6abb647c7c CSV         92562 TRUE     TRUE
```

## Importing data

`mtl_get()` downloads a Resource and returns it with proper column types:

``` r
stats <- mtl_get("permis-construction", resource = "6f875764-9353-43ee-9b7e-0a6abb647c7c")
```

If you leave out `resource`, montrealR uses the Dataset's only readable Resource, or lists the choices when there are several.

### Querying instead of downloading

The main permits CSV is 190 MB. Resources marked `queryable` live in the Portal's DataStore, so you can ask for just the rows and columns you need with `select`, `where` (SQL) and `limit`:

``` r
verdun <- mtl_get(
  "permis-construction",
  resource = "5232a72d-235a-48eb-ae20-bb9d501300ad",
  select = "date_emission, description_type_demande, nb_logements, longitude, latitude",
  where = "arrondissement = 'Verdun' AND date_emission >= '2024-01-01'"
)
```

DataStore columns are stored as text, so compare with quoted values (`'2024-01-01'`) or cast them (`nb_logements::int > 10`). The result's columns are converted to numbers and dates anyway, exactly as if you had downloaded the file.

Filtering a Resource that isn't queryable is an error, so montrealR never quietly downloads a huge file you didn't ask for.

### Maps

GeoJSON Resources come back as `sf` objects. To map a queried CSV, use `as_sf = TRUE`; montrealR turns its longitude/latitude columns into points (name other columns with `coords`):

``` r
verdun_map <- mtl_get(
  "permis-construction",
  resource = "5232a72d-235a-48eb-ae20-bb9d501300ad",
  where = "arrondissement = 'Verdun' AND date_emission >= '2024-01-01'",
  as_sf = TRUE
)
plot(sf::st_geometry(verdun_map))
```

### Caching

Every result is cached on disk, so re-running a script is instant. The cache follows the Resource's last update on the Portal, so new data is fetched automatically. Use `refresh = TRUE` to force a fresh copy, or `mtl_clear_cache()` to empty the cache.

## Language

Function names are in English. Data and Metadata (titles, column names, values) are never translated: they're exactly as the City publishes them, mostly in French.

## Roadmap

- Search the Portal and browse a Catalog of every Dataset and Resource
- More formats (Shapefile, XLSX, ...)

## License

Code: MIT. Data: published by the City of Montreal, mostly under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); check each Dataset's license on the Portal.
