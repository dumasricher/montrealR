# a Dataset with several readable Resources asks which one

    Code
      mtl_get("permis-construction")
    Condition
      Error in `mtl_get()`:
      ! Dataset "permis-construction" has 3 readable Resources; choose one with `resource`:
      * "5232a72d-235a-48eb-ae20-bb9d501300ad": Permis de construction, transformation et démolition (CSV, 187.4 MB, queryable)
      * "311f92e1-224f-43e5-83d3-f578ba23d104": Permis de construction, transformation et démolition (GeoJSON, 438.2 MB)
      * "6f875764-9353-43ee-9b7e-0a6abb647c7c": Statistiques sur les permis de construction, transformation et démolition (CSV, 92.6 KB, queryable)

# unknown and unreadable Resources are explained

    Code
      mtl_get("permis-construction", resource = "9c0569b0-1c40-4bf9-abef-add2771f3e21")
    Condition
      Error in `mtl_get()`:
      ! montrealR can't read SHP Resources yet.
      i Download it from <https://donnees.montreal.ca/dataset/d90eaf1b-2de8-43f0-923a-27a620ecdf41/resource/9c0569b0-1c40-4bf9-abef-add2771f3e21/download/permis-construction.zip>.

