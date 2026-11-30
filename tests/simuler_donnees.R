# =============================================================================
# tests/simuler_donnees.R : genere de FAUX trajets au meme schema que le fichier TLC
# pour tester tout le pipeline sans telecharger les vrais fichiers.
# Usage (depuis la racine) :  NYC_TEST=1 Rscript tests/simuler_donnees.R
# Les resultats obtenus sur ces donnees n'ont AUCUNE valeur scientifique.
# =============================================================================
Sys.setenv(NYC_TEST = "1")
source("config.R")
charger_packages(c("dplyr", "readr", "sf"))
set.seed(123)

n_zones <- 263; zones <- 1:n_zones
arch <- sample(c("centre_actif", "residentiel", "peripherie", "nocturne"), n_zones, TRUE,
               prob = c(.18, .32, .32, .18))
arch[c(132, 138)] <- "aeroport"
arch_nuit <- arch
arch_nuit[arch == "centre_actif" & runif(n_zones) < .25] <- "nocturne"   # certaines zones changent de profil la nuit
arch_nuit[arch == "residentiel"  & runif(n_zones) < .10] <- "centre_actif"

# lambda (trajets sur le mois), log-moyenne distance (miles), vitesse (mph), concentration des destinations
P <- list(
  centre_actif = list(jour = c(2200, log(1.7), 8, .6),  nuit = c(1800, log(2.1), 12, .7)),
  aeroport     = list(jour = c(3000, log(11), 25, 1.1), nuit = c(1500, log(12), 32, 1.1)),
  residentiel  = list(jour = c(500, log(2.6), 14, 1.0), nuit = c(350, log(3.4), 20, 1.2)),
  peripherie   = list(jour = c(45, log(4), 18, 1.6),    nuit = c(28, log(5), 24, 1.6)),
  nocturne     = list(jour = c(300, log(2.2), 13, .9),  nuit = c(1400, log(2.8), 19, .8)))

perm <- lapply(zones, function(z) sample(zones))
base <- as.POSIXct("2025-01-01 00:00:00", tz = "UTC")
lst <- list()
for (z in zones) for (per in c("jour", "nuit")) {
  a <- if (per == "jour") arch[z] else arch_nuit[z]
  p <- P[[a]][[per]]
  n <- rpois(1, p[1] * rlnorm(1, 0, .25)); if (n == 0) next
  h <- if (per == "jour") sample(6:17, n, TRUE) else sample(c(18:23, 0:5), n, TRUE)
  t0 <- base + (sample(0:30, n, TRUE)) * 86400 + h * 3600 + sample(0:3599, n, TRUE)
  dist <- rlnorm(n, p[2], ifelse(a == "aeroport", .35, .5))
  dur <- pmax(dist / p[3] * 60 * rlnorm(n, 0, .25) + 2, 2)
  lst[[length(lst) + 1]] <- data.frame(
    VendorID = sample(1:2, n, TRUE), tpep_pickup_datetime = t0,
    tpep_dropoff_datetime = t0 + dur * 60,
    passenger_count = sample(c(1, 1, 1, 2, 3, NA), n, TRUE), trip_distance = round(dist, 2),
    PULocationID = z, DOLocationID = sample(perm[[z]], n, TRUE, prob = (1:n_zones)^(-p[4])),
    fare_amount = round(3 + 2.5 * dist + .5 * dur, 2))
}
d <- bind_rows(lst); d$total_amount <- round(d$fare_amount * 1.2, 2)

# ---- Erreurs injectees (pour verifier que les regles de nettoyage les attrapent) ----------
n <- nrow(d); pick <- function(pct) sample(n, round(n * pct))
i <- pick(.004); d$tpep_dropoff_datetime[i] <- d$tpep_pickup_datetime[i] - 600
i <- pick(.003); d$trip_distance[i] <- 0
i <- pick(.002); d$trip_distance[i] <- runif(length(i), 150, 300)
i <- pick(.003); d$tpep_dropoff_datetime[i] <- d$tpep_pickup_datetime[i] + 5 * 3600
i <- pick(.002); d$tpep_dropoff_datetime[i] <- d$tpep_pickup_datetime[i] + 20
i <- pick(.003); d$trip_distance[i] <- 40; d$tpep_dropoff_datetime[i] <- d$tpep_pickup_datetime[i] + 600
i <- pick(.004); d$tpep_pickup_datetime[i] <- as.POSIXct(sample(c("2024-12-31 23:00:00", "2025-02-02 10:00:00", "2007-12-05 18:45:00"), length(i), TRUE), tz = "UTC")
i <- pick(.003); d$PULocationID[i] <- sample(c(264, 265), length(i), TRUE)
i <- pick(.0005); d$trip_distance[i] <- NA
d <- bind_rows(d, d[pick(.002), ])            # doublons exacts
d <- d[sample(nrow(d)), ]

write_csv(d, F_TRAJETS)

# ---- Table de correspondance des zones ------------------------------------------------------
a_ord <- arch
boro <- ifelse(a_ord == "centre_actif", "Manhattan",
               sample(c("Brooklyn", "Queens", "Bronx", "Staten Island", "Manhattan"), n_zones, TRUE))
boro[c(132, 138)] <- "Queens"; boro[1] <- "EWR"
svc <- ifelse(boro == "Manhattan" & a_ord != "peripherie", "Yellow Zone", "Boro Zone")
svc[c(132, 138)] <- "Airports"; svc[1] <- "EWR"
lookup <- data.frame(LocationID = 1:265,
                     Borough = c(boro, "Unknown", "N/A"),
                     Zone = c(sprintf("Zone %03d", zones), "NV", "NA"),
                     service_zone = c(svc, "N/A", "N/A"))
write_csv(lookup, F_LOOKUP)

# ---- Faux shapefile : grille 17 x 16, zones "actives" au centre -------------------------------
nc <- 17; nr <- 16
cell <- expand.grid(cx = 1:nc, cy = 1:nr)
cell$dist <- sqrt((cell$cx - (nc + 1) / 2)^2 + (cell$cy - (nr + 1) / 2)^2)
cell <- cell[order(cell$dist), ]
ordre_zone <- zones[order(match(arch, c("aeroport", "centre_actif", "nocturne", "residentiel", "peripherie")) + runif(n_zones, 0, .8))]
polys <- lapply(seq_len(n_zones), function(k) {
  x <- cell$cx[k] * 1000; y <- cell$cy[k] * 1000
  st_polygon(list(rbind(c(x, y), c(x + 1000, y), c(x + 1000, y + 1000), c(x, y + 1000), c(x, y))))
})
zs <- st_sf(LocationID = ordre_zone, zone = lookup$Zone[ordre_zone], borough = lookup$Borough[ordre_zone],
            geometry = st_sfc(polys, crs = 2263))
dir.create(F_SHAPE_DIR, showWarnings = FALSE, recursive = TRUE)
suppressWarnings(st_write(zs, file.path(F_SHAPE_DIR, "taxi_zones.shp"), delete_dsn = TRUE, quiet = TRUE))
message(sprintf("Donnees simulees : %d trajets -> %s", nrow(d), F_TRAJETS))
