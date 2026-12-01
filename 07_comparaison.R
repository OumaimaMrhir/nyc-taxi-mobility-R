# =============================================================================
# 07_comparaison.R : evaluation comparative EM / DBSCAN (Etape 7 du document)
# Nombre et taille des clusters, silhouette, Davies-Bouldin, Calinski-Harabasz,
# BIC (EM), bruit (DBSCAN), stabilite bootstrap, ARI EM/DBSCAN, validation externe
# avec service_zone (jamais utilisee pour l'entrainement).
# ATTENTION : les scores internes de DBSCAN sont calcules sur les seuls points
# regroupes ; ils sont donc compares a ceux d'EM sur ces MEMES points.
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr", "ggplot2", "mclust", "dbscan", "cluster"))

scaled <- lire_csv("zone_profiles_scaled.csv")
vars <- lire_csv("variables_retenues.csv") |> filter(statut == "retenue") |> pull(variable)
X <- as.matrix(scaled[vars]); n <- nrow(X)
em <- lire_csv("clusters_EM.csv"); db <- lire_csv("clusters_DBSCAN.csv")
fit_em <- readRDS(file.path(OUT_DIR, "modele_EM.rds")); fit_db <- readRDS(file.path(OUT_DIR, "modele_DBSCAN.rds"))
stopifnot(identical(em$id_profil, scaled$id_profil), identical(db$id_profil, scaled$id_profil))
lab_em <- em$cluster_EM; lab_db <- db$cluster_DBSCAN
reg <- lab_db != 0                                       # points regroupes par DBSCAN
if (!any(reg)) warning("DBSCAN : aucun point regroupe ; metriques partielles non definies.")

profils <- lire_csv("zone_profiles.csv") |> mutate(id_profil = paste0(PULocationID, "_", periode))
svc <- profils$service_zone[match(scaled$id_profil, profils$id_profil)]
svc[is.na(svc)] <- "inconnu"

f3 <- function(x) ifelse(length(x) == 0 || !is.finite(x), "n/a", sprintf("%.3f", x))
ind <- function(lab, masque) {
  if (sum(masque) < 2) return(list(sil = NA_real_, dbi = NA_real_, ch = NA_real_))
  list(sil = silhouette_moyenne(X[masque, , drop = FALSE], lab[masque]),
                                  dbi = indice_davies_bouldin(X[masque, , drop = FALSE], lab[masque]),
                                  ch  = indice_calinski_harabasz(X[masque, , drop = FALSE], lab[masque]))
}
tout <- rep(TRUE, n)
em_tout <- ind(lab_em, tout); em_reg <- ind(lab_em, reg); db_reg <- ind(lab_db, reg)

# ---- Stabilite : sous-echantillons aleatoires, ARI avec la partition de reference ---------------------------
boot <- bind_rows(lapply(seq_len(B_BOOT), function(b) {
  idx <- sort(sample(n, floor(PROP_BOOT * n)))
  f_em <- tryCatch(Mclust(X[idx, ], G = fit_em$G, modelNames = fit_em$modelName, verbose = FALSE), error = function(e) NULL)
  l_db <- dbscan(X[idx, ], eps = fit_db$eps, minPts = fit_db$minPts)$cluster
  tibble(b = b,
         EM = if (is.null(f_em)) NA_real_ else adjustedRandIndex(lab_em[idx], f_em$classification),
         DBSCAN = adjustedRandIndex(lab_db[idx], l_db))
}))
ecrire_csv(boot, "stabilite_bootstrap.csv")

# ---- Table comparative ------------------------------------------------------------------------------------------------------
ext <- function(lab, masque) if (sum(masque) > 1) adjustedRandIndex(lab[masque], svc[masque]) else NA_real_
ari_commun <- if (sum(reg) > 1) adjustedRandIndex(lab_em[reg], lab_db[reg]) else NA_real_
nmi_commun <- if (sum(reg) > 1) nmi(lab_em[reg], lab_db[reg]) else NA_real_
nmi_em_svc <- if (sum(reg) > 1) nmi(lab_em[reg], svc[reg]) else NA_real_
nmi_db_svc <- if (sum(reg) > 1) nmi(lab_db[reg], svc[reg]) else NA_real_
comp <- tibble::tribble(
  ~indicateur, ~EM, ~DBSCAN, ~note,
  "Nombre de clusters", as.character(length(unique(lab_em))), as.character(length(setdiff(unique(lab_db), 0))), "DBSCAN : hors bruit",
  "Taille des clusters (min a max)", resume_tailles(lab_em), resume_tailles(lab_db), "",
  "Profils non affectes (bruit)", "0 (0 %)", sprintf("%d (%.1f %%)", sum(!reg), 100 * mean(!reg)), "un point bruit n'est pas une erreur",
  "Silhouette (tous les points)", f3(em_tout$sil), "n/a", "DBSCAN non comparable sur tous les points",
  "Silhouette (points regroupes par DBSCAN)", f3(em_reg$sil), f3(db_reg$sil), "meme population : comparaison possible",
  "Davies-Bouldin (points regroupes)", f3(em_reg$dbi), f3(db_reg$dbi), "plus bas = mieux",
  "Calinski-Harabasz (points regroupes)", f3(em_reg$ch), f3(db_reg$ch), "plus haut = mieux",
  "Davies-Bouldin (tous les points)", f3(em_tout$dbi), "n/a", "plus bas = mieux",
  "Calinski-Harabasz (tous les points)", f3(em_tout$ch), "n/a", "plus haut = mieux",
  "BIC", f3(fit_em$bic), "n/a", "propre au modele de melange",
  sprintf("Stabilite : ARI moyen (%d sous-echantillons de %d %%)", B_BOOT, round(100 * PROP_BOOT)),
    f3(mean(boot$EM, na.rm = TRUE)), f3(mean(boot$DBSCAN, na.rm = TRUE)), "moyenne sur les tirages reussis ; DBSCAN : le bruit compte comme un groupe",
  "Stabilite : tirages ou l'ajustement echoue", sprintf("%d / %d", sum(is.na(boot$EM)), B_BOOT), sprintf("%d / %d", sum(is.na(boot$DBSCAN)), B_BOOT),
    "un echec EM signale un modele fragile (groupe trop petit, covariance singuliere)",
  "ARI EM / DBSCAN (points regroupes)", f3(ari_commun), "(idem)", "accord entre les deux partitions",
  "NMI EM / DBSCAN (points regroupes)", f3(nmi_commun), "(idem)", "",
  "Validation externe : ARI avec service_zone", f3(ext(lab_em, tout)), f3(ext(lab_db, reg)), "service_zone non utilisee pour l'entrainement ; DBSCAN hors bruit",
  "Validation externe : ARI avec service_zone (points regroupes)", f3(ext(lab_em, reg)), f3(ext(lab_db, reg)), "meme population",
  "Validation externe : NMI avec service_zone (points regroupes)", f3(nmi_em_svc), f3(nmi_db_svc), "",
  "Interpretabilite", "voir 05_EM_profils.png", "voir 06_DBSCAN_profils.png", "lecture a faire a la main, a discuter dans le rapport")
ecrire_csv(comp, "comparaison_EM_DBSCAN.csv")
ecrire_md(comp, file.path(OUT_DIR, "comparaison_EM_DBSCAN.md"))

ecrire_csv(as.data.frame(table(EM = lab_em, DBSCAN = lab_db)), "croisement_EM_DBSCAN.csv")

# ---- Figure : stabilite ------------------------------------------------------------------------------------------------------
p <- boot |> pivot_longer(c(EM, DBSCAN), names_to = "methode", values_to = "ARI") |>
  ggplot(aes(methode, ARI, colour = methode)) +
  geom_jitter(width = .12, height = 0, size = 2, alpha = .7, na.rm = TRUE) +
  stat_summary(fun = mean, geom = "crossbar", width = .45, colour = "#191919", linewidth = .4, na.rm = TRUE) +
  scale_colour_manual(values = c(EM = PAL[1], DBSCAN = PAL[2]), guide = "none") +
  labs(title = "Stabilité des groupes (ARI sur sous-échantillons)",
       subtitle = sprintf("%d tirages de %d %% des profils ; trait noir : moyenne\nAjustement EM en échec (non représenté) : %d tirage(s)",
                          B_BOOT, round(100 * PROP_BOOT), sum(is.na(boot$EM))),
       x = NULL, y = "ARI avec la partition de référence") +
  theme_projet()
sauver_fig(p, "07_stabilite", 6, 4.5)

cat("\n=== Comparaison EM / DBSCAN ===\n"); print(as.data.frame(comp[, 1:3]), row.names = FALSE, right = FALSE)
message("\n07_comparaison termine. Ne pas declarer une methode 'meilleure' sur un score isole.")
