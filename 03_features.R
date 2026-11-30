# =============================================================================
# 03_features.R : table zone x periode (Etape 3 du document)
# Unite d'analyse : une ligne par zone de depart et par periode (jour / nuit)
# Sortie : zone_profiles.csv
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr"))

propre <- lire_table(file.path(OUT_DIR, "taxi_cleaned"))
lookup <- read_csv(F_LOOKUP, show_col_types = FALSE)
zones_valides <- setdiff(lookup$LocationID, ZONES_EXCLUES)
n_zones_arrivee <- length(zones_valides)      # 263 : base de normalisation de l'entropie

# Diversite des destinations : entropie de Shannon normalisee (0 = une seule destination, 1 = uniforme)
diversite <- propre |>
  dplyr::count(PULocationID, periode, DOLocationID) |>
  group_by(PULocationID, periode) |>
  summarise(diversite_destinations = entropie_normalisee(n, n_zones_arrivee), .groups = "drop")

profils <- propre |>
  group_by(PULocationID, periode) |>
  summarise(n_trajets = n(),
            distance_moyenne_km = mean(dist_km),
            duree_moyenne_min   = mean(duree_min),
            taux_trajets_longs  = mean(dist_km > SEUIL_LONG_KM), .groups = "drop") |>
  left_join(diversite, by = c("PULocationID", "periode"))

# Grille complete zone x periode : les zones absentes d'une periode restent visibles
profils <- profils |>
  complete(PULocationID = zones_valides, periode = c("jour", "nuit"), fill = list(n_trajets = 0L)) |>
  mutate(trajets_par_heure = n_trajets / HEURES_PAR_PERIODE,
         statut = case_when(n_trajets == 0 ~ "absent",
                            n_trajets < MIN_TRAJETS ~ "peu_de_trajets",
                            TRUE ~ "fiable"),
         fiable = statut == "fiable") |>
  left_join(transmute(lookup, PULocationID = LocationID, zone = Zone, borough = Borough, service_zone),
            by = "PULocationID") |>
  select(PULocationID, zone, borough, service_zone, periode, n_trajets, statut, fiable,
         all_of(VARIABLES_CANDIDATES)) |>
  arrange(PULocationID, periode)

ecrire_csv(profils, "zone_profiles.csv")

# Zones non fiables ou absentes d'une periode (a discuter dans le rapport)
non_fiables <- profils |> filter(!fiable) |> select(PULocationID, zone, borough, periode, n_trajets, statut)
ecrire_csv(non_fiables, "zones_non_fiables.csv")

cat("\n=== Table zone x periode ===\n")
print(profils |> dplyr::count(periode, statut) |> as.data.frame(), row.names = FALSE)
cat(sprintf("\nProfils fiables : %d sur %d (seuil : %d trajets). Zones fiables jour ET nuit : %d\n",
            sum(profils$fiable), nrow(profils), MIN_TRAJETS,
            profils |> filter(fiable) |> dplyr::count(PULocationID) |> filter(n == 2) |> nrow()))
message("\n03_features termine.")