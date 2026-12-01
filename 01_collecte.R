# =============================================================================
# 01_collecte.R : telechargement des donnees officielles + exploration initiale
# (Etape 1 du document)
# =============================================================================
source("config.R")
charger_packages(c("dplyr", "lubridate", "readr"))

telecharger <- function(url, dest) {
  if (file.exists(dest)) { message("Deja present : ", dest); return(invisible(TRUE)) }
  message("Telechargement : ", url)
  ok <- tryCatch({ download.file(url, dest, mode = "wb", quiet = FALSE); TRUE },
                 error = function(e) { message("Echec : ", conditionMessage(e)); FALSE })
  if (!ok && file.exists(dest)) file.remove(dest)
  invisible(ok)
}

# ---- 1. Collecte (ignoree en mode test) -------------------------------------------------
if (!MODE_TEST) {
  telecharger(URL_TRAJETS, F_TRAJETS)
  telecharger(URL_LOOKUP,  F_LOOKUP)
  telecharger(URL_SHAPE,   F_SHAPE_ZIP)
  if (file.exists(F_SHAPE_ZIP) && is.na(chemin_shapefile())) {
    tryCatch(unzip(F_SHAPE_ZIP, exdir = F_SHAPE_DIR),
             error = function(e) message("Dezippage impossible : extraire ", F_SHAPE_ZIP,
                                         " a la main dans ", F_SHAPE_DIR))
  }
}
stopifnot("Fichier de trajets introuvable" = file.exists(F_TRAJETS),
          "Fichier de correspondance des zones introuvable" = file.exists(F_LOOKUP))

# ---- 2. Exploration initiale ---------------------------------------------------------------
message("Lecture des trajets...")
d <- lire_trajets(F_TRAJETS)
lookup <- read_csv(F_LOOKUP, show_col_types = FALSE)

duree_min <- as.numeric(difftime(d$tpep_dropoff_datetime, d$tpep_pickup_datetime, units = "mins"))

schema <- tibble(
  colonne = names(d),
  type    = vapply(d, function(x) class(x)[1], character(1)),
  n_na    = vapply(d, function(x) sum(is.na(x)), numeric(1)),
  pct_na  = round(100 * n_na / nrow(d), 3))
ecrire_csv(schema, "exploration_schema.csv")

q <- function(x, p) unname(quantile(x, p, na.rm = TRUE))
resume <- tibble(
  indicateur = c("Nombre de trajets", "Premier depart", "Dernier depart",
                 "Departs hors janvier 2026", "Arrivee avant ou egale au depart",
                 "Distance <= 0", "Distance mediane (miles)", "Distance p99 (miles)", "Distance max (miles)",
                 "Duree mediane (min)", "Duree p99 (min)", "Duree max (min)",
                 "Zones de depart distinctes", "Departs en zones 264/265",
                 "Zones dans la table de correspondance"),
  valeur = as.character(c(
    nrow(d), format(min(d$tpep_pickup_datetime, na.rm = TRUE)), format(max(d$tpep_pickup_datetime, na.rm = TRUE)),
    sum(d$tpep_pickup_datetime < DEBUT | d$tpep_pickup_datetime >= FIN, na.rm = TRUE),
    sum(duree_min <= 0, na.rm = TRUE),
    sum(d$trip_distance <= 0, na.rm = TRUE), round(q(d$trip_distance, .5), 2), round(q(d$trip_distance, .99), 2), round(max(d$trip_distance, na.rm = TRUE), 2),
    round(q(duree_min, .5), 1), round(q(duree_min, .99), 1), round(max(duree_min, na.rm = TRUE), 1),
    n_distinct(d$PULocationID), sum(d$PULocationID %in% ZONES_EXCLUES, na.rm = TRUE),
    nrow(lookup))))
ecrire_csv(resume, "exploration_resume.csv")

cat("\n=== Exploration initiale ===\n"); print(as.data.frame(resume), row.names = FALSE)
cat("\nValeurs manquantes (colonnes avec NA) :\n")
print(as.data.frame(schema[schema$n_na > 0, ]), row.names = FALSE)
message("\n01_collecte termine.")
