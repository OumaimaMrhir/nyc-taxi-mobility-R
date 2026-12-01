# =============================================================================
# utils.R : fonctions communes (chargees par config.R)
# =============================================================================

charger_packages <- function(pkgs) {
  manquants <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(manquants) > 0) {
    stop("Packages manquants : ", paste(manquants, collapse = ", "),
         "\nInstaller avec : install.packages(c(",
         paste0('"', manquants, '"', collapse = ", "), "))", call. = FALSE)
  }
  suppressPackageStartupMessages(invisible(lapply(pkgs, library, character.only = TRUE)))
}

# ---- Lecture / ecriture -------------------------------------------------------
COLONNES_TRAJETS <- c("VendorID", "tpep_pickup_datetime", "tpep_dropoff_datetime",
                      "passenger_count", "trip_distance", "PULocationID", "DOLocationID",
                      "fare_amount", "total_amount")

lire_trajets <- function(chemin) {
  if (grepl("\\.parquet$", chemin)) {
    if (!requireNamespace("arrow", quietly = TRUE))
      stop("Le package 'arrow' est requis pour lire le Parquet : install.packages(\"arrow\")", call. = FALSE)
    d <- as.data.frame(arrow::read_parquet(chemin, col_select = dplyr::all_of(COLONNES_TRAJETS)))
  } else {
    d <- as.data.frame(readr::read_csv(chemin, col_select = dplyr::all_of(COLONNES_TRAJETS),
                                       show_col_types = FALSE, locale = readr::locale(tz = "UTC")))
  }
  # Les heures du fichier sont deja en heure locale de New York : on ne les convertit pas.
  d$tpep_pickup_datetime  <- lubridate::force_tz(d$tpep_pickup_datetime,  "UTC")
  d$tpep_dropoff_datetime <- lubridate::force_tz(d$tpep_dropoff_datetime, "UTC")
  d
}

ecrire_table <- function(df, base) {
  if (requireNamespace("arrow", quietly = TRUE)) {
    arrow::write_parquet(df, paste0(base, ".parquet"))
  } else {
    saveRDS(df, paste0(base, ".rds"))
    message("(package 'arrow' absent : table enregistree en .rds au lieu de .parquet)")
  }
}

lire_table <- function(base) {
  if (file.exists(paste0(base, ".parquet"))) return(as.data.frame(arrow::read_parquet(paste0(base, ".parquet"))))
  if (file.exists(paste0(base, ".rds")))     return(readRDS(paste0(base, ".rds")))
  stop("Table introuvable : ", base, " (lancer d'abord 02_nettoyage.R)", call. = FALSE)
}

lire_csv <- function(nom, dossier = OUT_DIR) {
  chemin <- file.path(dossier, nom)
  if (!file.exists(chemin)) stop("Fichier introuvable : ", chemin, " (scripts precedents non lances ?)", call. = FALSE)
  as.data.frame(readr::read_csv(chemin, show_col_types = FALSE))
}

ecrire_csv <- function(df, nom, dossier = OUT_DIR) {
  readr::write_csv(df, file.path(dossier, nom))
  message("  -> ", file.path(dossier, nom))
}

ecrire_md <- function(df, chemin) {
  txt <- c(paste0("| ", paste(names(df), collapse = " | "), " |"),
           paste0("|", paste(rep("---", ncol(df)), collapse = "|"), "|"),
           apply(df, 1, function(r) paste0("| ", paste(r, collapse = " | "), " |")))
  writeLines(txt, chemin)
}

chemin_shapefile <- function() {
  f <- list.files(F_SHAPE_DIR, pattern = "\\.shp$", recursive = TRUE, full.names = TRUE)
  if (length(f) == 0) NA_character_ else f[1]
}

# ---- Statistiques -------------------------------------------------------------
asymetrie <- function(x) {
  x <- x[is.finite(x)]
  s <- sd(x)
  if (length(x) < 3 || s == 0) return(0)
  mean(((x - mean(x)) / s)^3)
}

entropie_normalisee <- function(n, n_max) {
  n <- n[!is.na(n) & n > 0]
  if (length(n) == 0 || !is.finite(n_max) || n_max <= 1) return(0)
  p <- n / sum(n)
  -sum(p * log(p)) / log(n_max)
}

nmi <- function(a, b) {
  t <- table(a, b); n <- sum(t)
  pij <- t / n; pi <- rowSums(pij); pj <- colSums(pij)
  mi <- sum(pij[pij > 0] * log(pij[pij > 0] / outer(pi, pj)[pij > 0]))
  h <- function(p) -sum(p[p > 0] * log(p[p > 0]))
  denom <- h(pi) + h(pj)
  if (denom == 0) NA_real_ else 2 * mi / denom
}

# ---- Indices internes de qualite du clustering ----------------------------------
silhouette_moyenne <- function(X, labels) {
  if (length(unique(labels)) < 2 || length(unique(labels)) >= nrow(X)) return(NA_real_)
  s <- cluster::silhouette(as.integer(factor(labels)), dist(X))
  mean(s[, "sil_width"])
}

indice_davies_bouldin <- function(X, labels) {
  X <- as.matrix(X); ids <- sort(unique(labels)); k <- length(ids)
  if (k < 2) return(NA_real_)
  cent <- t(vapply(ids, function(g) colMeans(X[labels == g, , drop = FALSE]), numeric(ncol(X))))
  S <- vapply(seq_along(ids), function(i) {
    Xi <- X[labels == ids[i], , drop = FALSE]
    mean(sqrt(rowSums(sweep(Xi, 2, cent[i, ])^2)))
  }, numeric(1))
  D <- as.matrix(dist(cent))
  if (any(D[upper.tri(D)] <= 0)) return(NA_real_)
  mean(vapply(seq_len(k), function(i) max((S[i] + S[-i]) / D[i, -i]), numeric(1)))
}

indice_calinski_harabasz <- function(X, labels) {
  X <- as.matrix(X); n <- nrow(X); ids <- sort(unique(labels)); k <- length(ids)
  if (k < 2 || n <= k) return(NA_real_)
  g <- colMeans(X); B <- 0; W <- 0
  for (id in ids) {
    Xi <- X[labels == id, , drop = FALSE]; ci <- colMeans(Xi)
    B <- B + nrow(Xi) * sum((ci - g)^2)
    W <- W + sum(sweep(Xi, 2, ci)^2)
  }
  if (!is.finite(W) || W <= 0) return(NA_real_)
  (B / (k - 1)) / (W / (n - k))
}

resume_tailles <- function(labels) {
  t <- table(labels[labels != 0])
  if (length(t) == 0) return("aucun cluster")
  paste0(min(t), " a ", max(t))
}

# ---- Graphiques : palette categorielle ordonnee (validee daltonisme), theme -----------
PAL <- c("#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2", "#ec4647")
COUL_BRUIT <- "#8a8a8a"
COUL_NON_CLASSEE <- "#e4e4e4"
SEQ_BAS <- "#cce3fd"; SEQ_HAUT <- "#0e3d7e"

theme_projet <- function(base_size = 11) {
  ggplot2::theme_minimal(base_size = base_size) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_line(colour = "#ececec", linewidth = 0.3),
      plot.title = ggplot2::element_text(face = "bold", colour = "#191919"),
      plot.subtitle = ggplot2::element_text(colour = "#666666"),
      plot.caption = ggplot2::element_text(colour = "#666666", hjust = 0),
      axis.text = ggplot2::element_text(colour = "#666666"),
      axis.title = ggplot2::element_text(colour = "#444444"),
      strip.text = ggplot2::element_text(face = "bold", colour = "#191919"),
      legend.position = "bottom")
}

sauver_fig <- function(p, nom, w = 8, h = 5) {
  chemin <- file.path(FIG_DIR, paste0(nom, ".png"))
  ggplot2::ggsave(chemin, p, width = w, height = h, dpi = 200, bg = "white")
  message("  -> ", chemin)
}

# Etiquettes de profils (noms saisis dans config.R apres lecture des resultats)
etiquette_cluster <- function(ids, noms = NULL, prefixe = "Profil") {
  ids <- as.character(ids)
  out <- ifelse(ids %in% c("0", "bruit"), "Bruit", paste(prefixe, ids))
  if (!is.null(noms)) {
    m <- match(ids, names(noms))
    out[!is.na(m)] <- unname(noms)[m[!is.na(m)]]
  }
  out
}

# Couleurs nommees par etiquette : ordre fixe, identique d'un graphique a l'autre
palette_clusters <- function(ids, noms = NULL, prefixe = "Profil") {
  ids <- unique(as.character(ids[!is.na(ids)]))
  vrais <- ids[!ids %in% c("0", "bruit")]
  vrais <- vrais[order(as.numeric(vrais))]
  if (length(vrais) > length(PAL)) warning("Plus de 8 groupes : les couleurs sont recyclees.")
  cols <- PAL[(seq_along(vrais) - 1) %% length(PAL) + 1]
  names(cols) <- etiquette_cluster(vrais, noms, prefixe)
  if (any(ids %in% c("0", "bruit"))) cols <- c(cols, Bruit = COUL_BRUIT)
  cols
}

formes_periode <- c(jour = 16, nuit = 17)   # rond = jour, triangle = nuit (encodage secondaire)

ETIQ_VAR <- c(trajets_par_heure = "Trajets par heure", distance_moyenne_km = "Distance moyenne (km)",
              duree_moyenne_min = "Durée moyenne (min)", taux_trajets_longs = "Taux de trajets longs",
              diversite_destinations = "Diversité des destinations")

# Heatmap des profils : moyenne standardisee (ecart a la moyenne generale) de chaque variable par groupe
heatmap_profils <- function(z_resume, col_cluster, noms = NULL, prefixe = "Profil", titre = "") {
  long <- tidyr::pivot_longer(z_resume, cols = dplyr::starts_with("z_"), names_to = "variable", values_to = "z")
  long$variable <- sub("^z_", "", long$variable)
  ids <- as.character(long[[col_cluster]])
  etiq <- etiquette_cluster(ids, noms, prefixe)
  ordre <- unique(etiq[order(suppressWarnings(as.numeric(ids)))])
  long$etiq <- factor(etiq, levels = rev(ordre))
  ggplot2::ggplot(long, ggplot2::aes(variable, etiq, fill = z)) +
    ggplot2::geom_tile(colour = "white", linewidth = 1) +
    ggplot2::geom_text(ggplot2::aes(label = sprintf("%.1f", z)), size = 3.4, colour = "#191919") +
    ggplot2::scale_fill_gradient2(low = PAL[1], mid = "#efefef", high = PAL[8], midpoint = 0,
                                  name = "Écart à la moyenne (écarts-types)") +
    ggplot2::scale_x_discrete(labels = function(b) scales::label_wrap(14)(unname(ETIQ_VAR[b]))) +
    ggplot2::labs(title = titre, x = NULL, y = NULL) +
    theme_projet() + ggplot2::theme(panel.grid = ggplot2::element_blank())
}
