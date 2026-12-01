# =============================================================================
# config.R : tous les parametres du projet (modifier ICI, pas dans les scripts)
# A lancer depuis la racine du projet (setwd("chemin/vers/nyc_taxi_R"))
# =============================================================================
options(stringsAsFactors = FALSE, timeout = 3600, scipen = 999)

# Mode test : NYC_TEST=1 utilise des donnees simulees (voir tests/simuler_donnees.R)
MODE_TEST <- identical(Sys.getenv("NYC_TEST"), "1")

# ---- Dossiers ---------------------------------------------------------------
DATA_DIR <- if (MODE_TEST) "data_test"    else "data"
OUT_DIR  <- if (MODE_TEST) "outputs_test" else "outputs"
FIG_DIR  <- if (MODE_TEST) "figures_test" else "figures"
for (d in c(DATA_DIR, OUT_DIR, FIG_DIR)) dir.create(d, showWarnings = FALSE, recursive = TRUE)

# ---- Sources officielles (NYC TLC) -------------------------------------------
URL_TRAJETS <- "https://d37ci6vzurychx.cloudfront.net/trip-data/yellow_tripdata_2026-01.parquet"
URL_LOOKUP  <- "https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv"
URL_SHAPE   <- "https://d37ci6vzurychx.cloudfront.net/misc/taxi_zones.zip"

F_TRAJETS   <- file.path(DATA_DIR, if (MODE_TEST) "trajets_simules.csv" else "yellow_tripdata_2026-01.parquet")
F_LOOKUP    <- file.path(DATA_DIR, "taxi_zone_lookup.csv")
F_SHAPE_ZIP <- file.path(DATA_DIR, "taxi_zones.zip")
F_SHAPE_DIR <- file.path(DATA_DIR, "taxi_zones")

# ---- Periode etudiee et definition jour / nuit --------------------------------
DEBUT   <- as.POSIXct("2026-01-01 00:00:00", tz = "UTC")
FIN     <- as.POSIXct("2026-02-01 00:00:00", tz = "UTC")   # exclu
N_JOURS <- as.integer(difftime(FIN, DEBUT, units = "days"))
HEURES_JOUR <- 6:17                       # jour = 06:00-17:59, nuit = 18:00-05:59
HEURES_PAR_PERIODE <- N_JOURS * 12        # 372 h pour le jour, 372 h pour la nuit

# ---- Regles de nettoyage (etape 2) ---------------------------------------------
MILE_KM        <- 1.60934
DUREE_MIN_MIN  <- 1       # minutes
DUREE_MAX_MIN  <- 180     # minutes
DIST_MAX_MILES <- 100     # miles (environ 160 km)
VITESSE_MAX_KMH <- 100
ZONES_EXCLUES  <- c(264, 265)   # Unknown / hors NYC

# ---- Profils zone x periode (etape 3) ------------------------------------------
SEUIL_LONG_KM <- 10     # trajet "long" si distance > 10 km
MIN_TRAJETS   <- 30     # profil fiable a partir de 30 trajets sur la periode
VARIABLES_CANDIDATES <- c("trajets_par_heure", "distance_moyenne_km", "duree_moyenne_min",
                          "taux_trajets_longs", "diversite_destinations")

# ---- Exploration et mise a l'echelle (etape 4) ----------------------------------
METHODE_CORR <- "spearman"   # robuste a l'asymetrie
SEUIL_CORR   <- 0.9          # |r| au-dessus : une des deux variables est retiree
MIN_VARIABLES <- 4           # on ne retire jamais en dessous de 4 variables (document : 4 a 6)
SEUIL_ASYM   <- 1            # asymetrie > 1 : transformation log(1 + x)

# ---- EM / melange gaussien (etape 5) --------------------------------------------
G_RANGE  <- 2:6              # nombres de composantes testes
N_INIT   <- 10               # initialisations aleatoires par G (stabilite)
PROP_INIT <- 0.7             # part des donnees utilisee pour initialiser
G_EM     <- NULL             # NULL = choix par BIC ; sinon fixer, ex. G_EM <- 4

# ---- DBSCAN (etape 6) -------------------------------------------------------------
MINPTS_GRILLE      <- c(4, 5, 6, 8, 10)
DBSCAN_EPS         <- NULL   # NULL = choix automatique (regle ci-dessous) ; sinon fixer
DBSCAN_MINPTS      <- NULL
DBSCAN_MAX_BRUIT   <- 0.20   # regle de choix : au plus 20 % de bruit
DBSCAN_MAX_CLUSTERS <- 10

# ---- Comparaison et stabilite (etape 7) --------------------------------------------
B_BOOT    <- 50              # sous-echantillons
PROP_BOOT <- 0.8

# ---- Analyse jour / nuit (section 7) --------------------------------------------------
METHODE_REFERENCE <- "EM"    # "EM" ou "DBSCAN" : modele de reference pour les transitions

# ---- Noms des profils EM et DBSCAN -------------------------------------------

NOMS_PROFILS_EM <- c(
  "1" = "Forte activite - trajets longs",
  "2" = "Tres faible activite - trajets longs",
  "3" = "Tres forte activite - trajets courts",
  "4" = "Activite intermediaire - trajets moderes",
  "5" = "Faible activite - duree elevee"
)

NOMS_PROFILS_DBSCAN <- c(
  "1" = "Profil dominant",
  "2" = "Faible activite - faible diversite"
)
# ---- Fiches "identite de mobilite" (NULL = 3 zones au plus fort MSS + 1 zone stable) ---
FICHES_ZONES <- NULL

SEED <- 2026
source("utils.R")

# Surcharges propres au scenario
MIN_TRAJETS <- 50
NOMS_PROFILS_EM <- NULL
NOMS_PROFILS_DBSCAN <- NULL
METHODE_REFERENCE <- "EM"
DATA_DIR <- "C:/Users/kacem/Desktop/nyc-taxi-mobility-R/data"
F_LOOKUP <- file.path(DATA_DIR, "taxi_zone_lookup.csv")
F_TRAJETS <- file.path(DATA_DIR, "yellow_tripdata_2026-01.parquet")
F_SHAPE_ZIP <- file.path(DATA_DIR, "taxi_zones.zip")
F_SHAPE_DIR <- file.path(DATA_DIR, "taxi_zones")
