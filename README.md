# montrealR

<!-- badges: start -->
<!-- badges: end -->

montrealR brings the City of Montreal's open data ([Données ouvertes](https://donnees.montreal.ca)) into R as ready-to-use tibbles and `sf` objects. It's a thin wrapper around the Portal, in the spirit of [VancouvR](https://mountainmath.github.io/VancouvR/).

montrealR is at an early stage: it searches the whole Portal, reads **CSV** and **GeoJSON** Resources from any Dataset, and it's tested on the [building permits](https://donnees.montreal.ca/dataset/permis-construction) Dataset.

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

## Finding data

`mtl_search()` searches the Portal by keyword, Theme or Organisation and returns one row per Dataset. Metadata is in French, so search in French; accents are optional (`"velo"` finds the same Datasets as `"vélo"`).

``` r
mtl_search("permis construction")[, c("dataset", "n_resources", "any_queryable")]
#> # A tibble: 3 × 3
#>   dataset                                    n_resources any_queryable
#>   <chr>                                            <int> <lgl>
#> 1 permis-construction                                  5 TRUE
#> 2 mesure-harmonisee-delais-delivrance-permis           1 TRUE
#> 3 ententes-reglement-metropole-mixte                   3 TRUE

# Everything BIXI publishes about transport
mtl_search(theme = "transport", organisation = "bixi")[, c("dataset", "title")]
#> # A tibble: 2 × 2
#>   dataset                          title
#>   <chr>                            <chr>
#> 1 bixi-etat-des-stations           État des stations
#> 2 bixi-historique-des-deplacements Historique des déplacements
```

`mtl_catalog()` gives every Resource of every Dataset in one tibble, with the same columns as `mtl_resources()` plus the Dataset each belongs to, so you can filter across the whole Portal:

``` r
catalog <- mtl_catalog()
csv <- catalog[catalog$format == "CSV" & catalog$queryable, ]
```

The Catalog is cached for the day; use `refresh = TRUE` to rebuild it now.

The full workflow is search, then list Resources, then get:

``` r
mtl_search("permis construction")$dataset[[1]]
#> [1] "permis-construction"
mtl_resources("permis-construction")
mtl_get("permis-construction", resource = "6f875764-9353-43ee-9b7e-0a6abb647c7c")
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

Every result, and the day's Catalog, is cached on disk, so re-running a script is instant. The cache follows the Resource's last update on the Portal, so new data is fetched automatically. Use `refresh = TRUE` to force a fresh copy, or `mtl_clear_cache()` to empty the cache. Searches aren't cached: `mtl_search()` always shows the Portal as it is now.

## Language

Function names are in English. Data and Metadata (titles, column names, values) are never translated: they're exactly as the City publishes them, mostly in French.

## Roadmap

- More formats (Shapefile, XLSX, ...)

## License

Code: MIT. Data: published by the City of Montreal, mostly under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); check each Dataset's license on the Portal.
