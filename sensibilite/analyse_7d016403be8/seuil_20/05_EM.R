# =============================================================================
# 05_EM.R : melange de gaussiennes estime par EM (Etape 5 du document)
# - G de 2 a 6 composantes (G_RANGE), tous les modeles de covariance de mclust
# - plusieurs initialisations aleatoires par G (stabilite)
# - choix du G : BIC, stabilite et interpretabilite (G_EM dans config.R pour forcer)
# - sorties : clusters_EM.csv (etiquette + probabilites d'appartenance)
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr", "ggplot2", "mclust"))

scaled <- lire_csv("zone_profiles_scaled.csv")
vars <- lire_csv("variables_retenues.csv") |> filter(statut == "retenue") |> pull(variable)
X <- as.matrix(scaled[vars]); rownames(X) <- scaled$id_profil
n <- nrow(X)
message(sprintf("EM sur %d profils et %d variables : %s", n, length(vars), paste(vars, collapse = ", ")))

# ---- 1. Run de reference (initialisation hierarchique) ----------------------------------------------
ref <- Mclust(X, G = G_RANGE, verbose = FALSE)
bic_mat <- unclass(ref$BIC)
bic_par_G <- apply(bic_mat, 1, function(x) if (all(is.na(x))) NA_real_ else max(x, na.rm = TRUE))
modele_par_G <- apply(bic_mat, 1, function(x) if (all(is.na(x))) NA_character_ else colnames(bic_mat)[which.max(x)])

# ---- 2. Stabilite aux initialisations (sous-echantillons aleatoires pour l'init hierarchique) ----------
stab <- bind_rows(lapply(G_RANGE, function(g) {
  m <- modele_par_G[as.character(g)]
  if (is.na(m)) return(NULL)
  fit_ref <- Mclust(X, G = g, modelNames = m, verbose = FALSE)
  if (is.null(fit_ref)) return(NULL)
  runs <- lapply(seq_len(N_INIT), function(i) {
    sub <- sample(n, ceiling(PROP_INIT * n))
    f <- tryCatch(Mclust(X, G = g, modelNames = m, initialization = list(subset = sub), verbose = FALSE),
                  error = function(e) NULL)
    if (is.null(f)) return(NULL)
    c(bic = f$bic, ari = adjustedRandIndex(fit_ref$classification, f$classification))
  })
  runs <- do.call(rbind, Filter(Negate(is.null), runs))
  tibble(G = g, modele = m, BIC_reference = unname(bic_par_G[as.character(g)]),
         n_init_ok = if (is.null(runs)) 0L else nrow(runs),
         BIC_init_min = if (is.null(runs)) NA_real_ else min(runs[, "bic"]),
         BIC_init_max = if (is.null(runs)) NA_real_ else max(runs[, "bic"]),
         ARI_init_moyen = if (is.null(runs)) NA_real_ else mean(runs[, "ari"]),
         ARI_init_min = if (is.null(runs)) NA_real_ else min(runs[, "ari"]))
})) |> mutate(across(where(is.numeric), ~ round(.x, 4)))
ecrire_csv(stab, "EM_bic_par_G.csv")

# ---- 3. Choix de G et modele final -----------------------------------------------------------------------------
G_bic <- as.integer(names(which.max(bic_par_G)))
G_final <- if (!is.null(G_EM)) G_EM else G_bic
m_final <- if (as.character(G_final) %in% names(modele_par_G) && !is.na(modele_par_G[as.character(G_final)]))
  unname(modele_par_G[as.character(G_final)]) else NULL
fin <- Mclust(X, G = G_final, modelNames = m_final, verbose = FALSE)
stopifnot("Le modele EM final n'a pas converge" = !is.null(fin))
saveRDS(fin, file.path(OUT_DIR, "modele_EM.rds"))
message(sprintf("G propose par le BIC : %d | G retenu : %d | modele de covariance : %s", G_bic, G_final, fin$modelName))

# ---- 4. Affectations et probabilites ------------------------------------------------------------------------------
probs <- as.data.frame(fin$z); names(probs) <- paste0("prob_", seq_len(G_final))
clusters <- bind_cols(scaled[c("id_profil", "PULocationID", "periode")],
                      cluster_EM = as.integer(fin$classification),
                      prob_max = round(apply(fin$z, 1, max), 4),
                      round(probs, 4))
ecrire_csv(clusters, "clusters_EM.csv")

# ---- 5. Description des groupes (valeurs observees, apres calcul) -------------------------------------------------
profils <- lire_csv("zone_profiles.csv") |> mutate(id_profil = paste0(PULocationID, "_", periode))
orig <- clusters |> select(id_profil, cluster_EM, periode) |>
  left_join(profils |> select(id_profil, n_trajets, all_of(vars)), by = "id_profil")
resume <- orig |> group_by(cluster_EM) |>
  summarise(n_profils = n(), pct_profils_jour = round(100 * mean(periode == "jour"), 1),
            trajets_median = median(n_trajets), across(all_of(vars), ~ round(mean(.x), 3)), .groups = "drop")
ecrire_csv(resume, "profils_clusters_EM.csv")

z_resume <- clusters |> select(id_profil, cluster_EM) |> left_join(scaled |> select(id_profil, all_of(vars)), by = "id_profil") |>
  group_by(cluster_EM) |> summarise(across(all_of(vars), mean, .names = "z_{.col}"), .groups = "drop")
sauver_fig(heatmap_profils(z_resume, "cluster_EM", NOMS_PROFILS_EM, "Profil",
                           sprintf("Profils EM : écart de chaque groupe à la moyenne (G = %d)", G_final)),
           "05_EM_profils", 8, 3 + 0.5 * G_final)

# ---- 6. Figure : BIC et stabilite par G ---------------------------------------------------------------------------------
long <- stab |> transmute(G, `BIC (meilleur modèle de covariance)` = BIC_reference,
                          `Stabilité : ARI moyen entre initialisations` = ARI_init_moyen) |>
  pivot_longer(-G, names_to = "indicateur", values_to = "valeur")
p <- ggplot(long, aes(G, valeur)) +
  geom_vline(xintercept = G_final, linetype = "dashed", colour = "#8a8a8a") +
  geom_line(colour = PAL[1], linewidth = .8) + geom_point(colour = PAL[1], size = 2.5) +
  facet_wrap(~indicateur, scales = "free_y", ncol = 2) +
  scale_x_continuous(breaks = G_RANGE) +
  labs(title = "EM : choix du nombre de composantes", x = "Nombre de composantes G", y = NULL,
       subtitle = sprintf("Pointillés : G retenu = %d", G_final)) +
  theme_projet()
sauver_fig(p, "05_EM_bic_stabilite", 9, 4)

cat("\n=== EM : BIC et stabilite par G ===\n"); print(as.data.frame(stab), row.names = FALSE)
cat("\n=== Profils EM (valeurs observees moyennes) ===\n"); print(as.data.frame(resume), row.names = FALSE)
message("\n05_EM termine. Lire profils_clusters_EM.csv puis nommer les profils dans config.R (NOMS_PROFILS_EM).")
