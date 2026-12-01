# =============================================================================
# 06_DBSCAN.R : clustering par densite (Etape 6 du document)
# Memes variables standardisees que pour EM. eps et minPts sont explores sur une
# grille a l'aide du graphique des distances au k-ieme voisin. Un point "bruit"
# n'est pas une erreur ni une anomalie metier : c'est un profil isole.
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr", "ggplot2", "dbscan", "cluster"))

scaled <- lire_csv("zone_profiles_scaled.csv")
vars <- lire_csv("variables_retenues.csv") |> filter(statut == "retenue") |> pull(variable)
X <- as.matrix(scaled[vars]); rownames(X) <- scaled$id_profil
n <- nrow(X)

# ---- 1. Distances au k-ieme voisin (k = minPts - 1 : le point compte dans minPts) ------------------------------
kd <- bind_rows(lapply(MINPTS_GRILLE, function(mp)
  tibble(minPts = mp, rang = seq_len(n), dist_k = sort(kNNdist(X, k = mp - 1)))))

# ---- 2. Grille eps x minPts -------------------------------------------------------------------------------------------------
lo <- quantile(kNNdist(X, k = min(MINPTS_GRILLE) - 1), .30)
hi <- quantile(kNNdist(X, k = max(MINPTS_GRILLE) - 1), .95)
eps_grille <- unique(round(seq(lo, hi, length.out = 16), 3))

grille <- bind_rows(lapply(MINPTS_GRILLE, function(mp) bind_rows(lapply(eps_grille, function(e) {
  lab <- dbscan(X, eps = e, minPts = mp)$cluster
  k <- length(setdiff(unique(lab), 0L)); reg <- lab != 0
  tibble(eps = e, minPts = mp, n_clusters = k, pct_bruit = round(100 * mean(lab == 0), 1),
         part_plus_gros_cluster = if (k > 0) round(100 * max(table(lab[reg])) / sum(reg), 1) else NA_real_,
         silhouette_hors_bruit = if (k >= 2 && sum(reg) > k) round(silhouette_moyenne(X[reg, ], lab[reg]), 4) else NA_real_)
}))))
ecrire_csv(grille, "DBSCAN_grille.csv")

# ---- 3. Choix des parametres (point de depart : a confirmer sur le graphique k-distance) --------------------------
if (!is.null(DBSCAN_EPS) && !is.null(DBSCAN_MINPTS)) {
  eps_f <- DBSCAN_EPS; mp_f <- DBSCAN_MINPTS; regle <- "parametres fixes dans config.R"
} else {
  cand <- grille |> filter(n_clusters >= 2, n_clusters <= DBSCAN_MAX_CLUSTERS,
                            pct_bruit <= 100 * DBSCAN_MAX_BRUIT,
                            is.finite(silhouette_hors_bruit))
  if (nrow(cand) > 0) {
    ch <- cand |> arrange(desc(silhouette_hors_bruit), pct_bruit) |> slice(1)
    regle <- sprintf("silhouette maximale parmi %d combinaisons (2 a %d clusters, bruit <= %d %%)",
                     nrow(cand), DBSCAN_MAX_CLUSTERS, round(100 * DBSCAN_MAX_BRUIT))
  } else {
    ch <- (grille |> filter(n_clusters >= 2) |> arrange(pct_bruit) |> slice(1))
    if (nrow(ch) == 0) ch <- grille |> arrange(desc(n_clusters), pct_bruit) |> slice(1)
    regle <- "AUCUNE combinaison ne respecte la regle : repli sur le moins de bruit. Fixer DBSCAN_EPS/DBSCAN_MINPTS."
    warning(regle)
  }
  eps_f <- ch$eps; mp_f <- ch$minPts
}
message(sprintf("DBSCAN retenu : eps = %.3f, minPts = %d (%s)", eps_f, mp_f, regle))

fin <- dbscan(X, eps = eps_f, minPts = mp_f)
lab <- fin$cluster
saveRDS(fin, file.path(OUT_DIR, "modele_DBSCAN.rds"))

clusters <- bind_cols(scaled[c("id_profil", "PULocationID", "periode")],
                      cluster_DBSCAN = as.integer(lab), bruit = lab == 0)
ecrire_csv(clusters, "clusters_DBSCAN.csv")

# ---- 4. Description des groupes (le groupe 0 = bruit) -----------------------------------------------------------------------
profils <- lire_csv("zone_profiles.csv") |> mutate(id_profil = paste0(PULocationID, "_", periode))
orig <- clusters |> select(id_profil, cluster_DBSCAN, periode) |>
  left_join(profils |> select(id_profil, n_trajets, all_of(vars)), by = "id_profil")
resume <- orig |> group_by(cluster_DBSCAN) |>
  summarise(n_profils = n(), pct_profils_jour = round(100 * mean(periode == "jour"), 1),
            trajets_median = median(n_trajets), across(all_of(vars), ~ round(mean(.x), 3)), .groups = "drop")
ecrire_csv(resume, "profils_clusters_DBSCAN.csv")

z_resume <- clusters |> select(id_profil, cluster_DBSCAN) |> left_join(scaled |> select(id_profil, all_of(vars)), by = "id_profil") |>
  group_by(cluster_DBSCAN) |> summarise(across(all_of(vars), mean, .names = "z_{.col}"), .groups = "drop")
sauver_fig(heatmap_profils(z_resume, "cluster_DBSCAN", NOMS_PROFILS_DBSCAN, "Groupe",
                           sprintf("Groupes DBSCAN : écart à la moyenne (eps = %.2f, minPts = %d)", eps_f, mp_f)),
           "06_DBSCAN_profils", 8, 3 + 0.5 * length(unique(lab)))

# ---- 5. Figures : distances au k-ieme voisin, puis grille de parametres -------------------------------------------------
p_kd <- ggplot(kd, aes(rang, dist_k, colour = factor(minPts))) +
  geom_line(linewidth = .8) +
  geom_hline(yintercept = eps_f, linetype = "dashed", colour = "#8a8a8a") +
  annotate("text", x = 1, y = eps_f, label = sprintf("eps retenu = %.2f", eps_f), vjust = -.6, hjust = 0, colour = "#666666", size = 3.4) +
  scale_colour_manual(values = PAL[seq_along(MINPTS_GRILLE)], name = "minPts") +
  coord_cartesian(ylim = c(0, max(quantile(kd$dist_k, .97) * 1.5, eps_f * 1.5))) +
  labs(title = "DBSCAN : distance au k-ième voisin (k = minPts − 1)", x = "Profils classés par distance croissante",
       y = "Distance au k-ième voisin",
       subtitle = "Le coude de la courbe indique l'ordre de grandeur de eps (axe vertical tronqué)") +
  theme_projet()
sauver_fig(p_kd, "06_DBSCAN_kdistance", 8, 5)

g2 <- grille |> mutate(choisi = abs(eps - eps_f) < 1e-9 & minPts == mp_f,
                       eps_c = factor(sprintf("%.2f", eps), levels = unique(sprintf("%.2f", eps))), minPts_c = factor(minPts))
p_gr <- ggplot(g2, aes(eps_c, minPts_c, fill = pct_bruit)) +
  geom_tile(colour = "white", linewidth = .8) +
  geom_tile(data = filter(g2, choisi), fill = NA, colour = "#191919", linewidth = 1.1) +
  geom_text(aes(label = n_clusters), size = 3.2, colour = "#191919") +
  scale_fill_gradient(low = SEQ_BAS, high = SEQ_HAUT, name = "% de bruit") +
  labs(title = "DBSCAN : exploration de eps et minPts", x = "eps", y = "minPts",
       subtitle = "Chiffre dans la case : nombre de clusters. Cadre noir : combinaison retenue") +
  theme_projet() + theme(axis.text.x = element_text(angle = 45, hjust = 1), panel.grid = element_blank())
sauver_fig(p_gr, "06_DBSCAN_grille", 9, 4.5)

cat("\n=== DBSCAN : groupes obtenus ===\n"); print(as.data.frame(resume), row.names = FALSE)
cat(sprintf("\nBruit : %d profils (%.1f %%)\n", sum(lab == 0), 100 * mean(lab == 0)))
message("\n06_DBSCAN termine. Verifier eps sur 06_DBSCAN_kdistance.png ; fixer DBSCAN_EPS/DBSCAN_MINPTS dans config.R si besoin.")
