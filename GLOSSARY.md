# montrealR

An R package for pulling the City of Montreal's open data (Données ouvertes, donnees.montreal.ca) into R as ready-to-use tables.

## Language

**Portal**:
The City of Montreal's open data site, donnees.montreal.ca, which publishes every Dataset.
_Avoid_: API, site, CKAN (when talking to users)

**Dataset**:
A named collection published on the Portal about one subject (e.g. air quality index), grouping one or more Resources.
_Avoid_: Package, table

**Resource**:
A single file or table inside a Dataset, in one format (CSV, GeoJSON, SHP, PDF…). It is the thing that actually becomes a table in R.
_Avoid_: File, distribution, layer

**DataStore**:
The Portal's queryable database copy of some Resources, which allows filtering and selecting rows on the server instead of downloading the whole file.
_Avoid_: Database, API

**Queryable Resource**:
A Resource that is in the DataStore, so it can be filtered and selected on the Portal before it reaches R.
_Avoid_: Indexed resource, API resource

**Theme**:
One of the Portal's subject categories (e.g. Transport, Santé) that Datasets are classified under; a Dataset can have several or none. Called "groups" in CKAN.
_Avoid_: Group, category, topic

**Organisation**:
The body that publishes a Dataset on the Portal, e.g. Ville de Montréal, the STM or BIXI.
_Avoid_: Publisher, owner, organization (in prose)

**Catalog**:
A browsable listing of every Dataset and Resource currently on the Portal, built from the Portal itself.
_Avoid_: Glossary, index, inventory

**Metadata**:
The Portal's own descriptive text about a Dataset or Resource (title, description, organisation, dates), kept in the City's original language and never translated.
