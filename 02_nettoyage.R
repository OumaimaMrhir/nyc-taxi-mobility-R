# =============================================================================
# 02_nettoyage.R : nettoyage et qualite (Etape 2 du document)
# Chaque regle est appliquee a la suite ; le journal de qualite compte les
# trajets supprimes par regle. Sorties : taxi_cleaned, journal_qualite.csv
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "lubridate", "readr", "vctrs"))

d <- lire_trajets(F_TRAJETS)
lookup <- read_csv(F_LOOKUP, show_col_types = FALSE)
zones_valides <- setdiff(lookup$LocationID, ZONES_EXCLUES)
n_initial <- nrow(d)

# Variables derivees (les miles sont convertis en kilometres : 1 mile = 1,60934 km)
d$duree_min  <- as.numeric(difftime(d$tpep_dropoff_datetime, d$tpep_pickup_datetime, units = "mins"))
d$dist_km    <- d$trip_distance * MILE_KM
d$vitesse_kmh <- d$dist_km / (d$duree_min / 60)

cols_utiles <- c("tpep_pickup_datetime", "tpep_dropoff_datetime", "trip_distance", "PULocationID", "DOLocationID")
cols_doublons <- COLONNES_TRAJETS

regles <- list(
  list(nom = "Valeurs manquantes (colonnes utilisees)",
       critere = "pickup, dropoff, distance, zones non manquants",
       garder = function(x) complete.cases(x[, cols_utiles])),
  list(nom = "Periode etudiee",
       critere = "depart entre le 01/01/2026 et le 31/01/2026",
       garder = function(x) x$tpep_pickup_datetime >= DEBUT & x$tpep_pickup_datetime < FIN),
  list(nom = "Coherence temporelle",
       critere = "arrivee strictement apres le depart",
       garder = function(x) x$tpep_dropoff_datetime > x$tpep_pickup_datetime),
  list(nom = "Duree plausible",
       critere = sprintf("entre %d min et %d min", DUREE_MIN_MIN, DUREE_MAX_MIN),
       garder = function(x) x$duree_min >= DUREE_MIN_MIN & x$duree_min <= DUREE_MAX_MIN),
  list(nom = "Distance plausible",
       critere = sprintf("> 0 et < %d miles", DIST_MAX_MILES),
       garder = function(x) x$trip_distance > 0 & x$trip_distance < DIST_MAX_MILES),
  list(nom = "Vitesse moyenne plausible",
       critere = sprintf("< %d km/h", VITESSE_MAX_KMH),
       garder = function(x) x$vitesse_kmh < VITESSE_MAX_KMH),
  list(nom = "Zones valides",
       critere = "zones dans la table de correspondance, hors 264 et 265",
       garder = function(x) x$PULocationID %in% zones_valides & x$DOLocationID %in% zones_valides),
  list(nom = "Doublons exacts",
       critere = "lignes strictement identiques (9 colonnes), 1re occurrence conservee",
       garder = function(x) { k <- rep(FALSE, nrow(x)); k[vctrs::vec_unique_loc(x[, cols_doublons])] <- TRUE; k }))

journal <- vector("list", length(regles))
for (i in seq_along(regles)) {
  r <- regles[[i]]
  garder <- r$garder(d); garder[is.na(garder)] <- FALSE
  n_avant <- nrow(d)
  d <- d[garder, , drop = FALSE]
  journal[[i]] <- tibble(regle = r$nom, critere = r$critere, n_avant = n_avant,
                         n_supprimes = n_avant - nrow(d),
                         pct_du_total_initial = round(100 * (n_avant - nrow(d)) / n_initial, 3),
                         n_apres = nrow(d))
  message(sprintf("  %-42s -%d", r$nom, n_avant - nrow(d)))
}
journal <- bind_rows(journal)
ecrire_csv(journal, "journal_qualite.csv")

# Valeurs manquantes non bloquantes : passenger_count n'entre pas dans les profils
na_hors_profils <- sum(is.na(d$passenger_count))

# Table nettoyee
d$heure   <- hour(d$tpep_pickup_datetime)
d$periode <- if_else(d$heure %in% HEURES_JOUR, "jour", "nuit")
propre <- d[, c("tpep_pickup_datetime", "tpep_dropoff_datetime", "PULocationID", "DOLocationID",
                "dist_km", "duree_min", "vitesse_kmh", "heure", "periode")]
ecrire_table(propre, file.path(OUT_DIR, "taxi_cleaned"))

cat("\n=== Journal de qualite ===\n"); print(as.data.frame(journal[, c("regle", "n_supprimes", "pct_du_total_initial", "n_apres")]), row.names = FALSE)
cat(sprintf("\nTrajets initiaux : %d | conserves : %d (%.2f %%) | supprimes : %d\n",
            n_initial, nrow(propre), 100 * nrow(propre) / n_initial, n_initial - nrow(propre)))
cat(sprintf("passenger_count manquant (conserve, variable non utilisee) : %d\n", na_hors_profils))
message("\n02_nettoyage termine.")
