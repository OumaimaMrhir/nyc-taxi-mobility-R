# =============================================================================
# 04_exploration.R : exploration, choix des variables et mise a l'echelle
# (Etape 4 du document) : distributions, correlations, ecarts jour/nuit,
# elimination des redondances, transformation log des variables asymetriques,
# standardisation. L'ACP sert uniquement a visualiser.
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr", "ggplot2"))

etiq_var <- ETIQ_VAR
COUL_PERIODE <- c(jour = PAL[1], nuit = PAL[2])

profils <- lire_csv("zone_profiles.csv")
fiables <- profils |> filter(fiable) |> mutate(id_profil = paste0(PULocationID, "_", periode))

# ---- 1. Statistiques descriptives par periode ---------------------------------------------------
stats <- fiables |>
  pivot_longer(all_of(VARIABLES_CANDIDATES), names_to = "variable", values_to = "valeur") |>
  group_by(variable, periode) |>
  summarise(n = n(), moyenne = mean(valeur), mediane = median(valeur), ecart_type = sd(valeur),
            min = min(valeur), q1 = quantile(valeur, .25), q3 = quantile(valeur, .75), max = max(valeur),
            asymetrie = asymetrie(valeur), .groups = "drop")
ecrire_csv(stats, "stats_descriptives.csv")

# ---- 2. Distributions -----------------------------------------------------------------------------
p_dist <- fiables |>
  pivot_longer(all_of(VARIABLES_CANDIDATES), names_to = "variable", values_to = "valeur") |>
  ggplot(aes(valeur, fill = periode)) +
  geom_histogram(position = "identity", alpha = .6, bins = 30, colour = "white", linewidth = .15) +
  facet_wrap(~variable, scales = "free", labeller = as_labeller(etiq_var)) +
  scale_fill_manual(values = COUL_PERIODE, name = NULL) +
  labs(title = "Distribution des variables par période", x = NULL, y = "Nombre de profils",
       subtitle = "Profils zone × période fiables, avant transformation") +
  theme_projet()
sauver_fig(p_dist, "04_distributions", 9, 6)

# ---- 3. Correlations -------------------------------------------------------------------------------------
cm <- cor(fiables[VARIABLES_CANDIDATES], method = METHODE_CORR)
ecrire_csv(as.data.frame(cm) |> tibble::rownames_to_column("variable"), "correlations.csv")
p_cor <- as.data.frame(as.table(cm)) |>
  mutate(Var1 = factor(Var1, levels = VARIABLES_CANDIDATES), Var2 = factor(Var2, levels = rev(VARIABLES_CANDIDATES))) |>
  ggplot(aes(Var1, Var2, fill = Freq)) +
  geom_tile(colour = "white", linewidth = 1) +
  geom_text(aes(label = sprintf("%.2f", Freq)), colour = "#191919", size = 3.6) +
  scale_fill_gradient2(low = PAL[1], mid = "#efefef", high = PAL[8], midpoint = 0, limits = c(-1, 1), name = "Corrélation") +
  scale_x_discrete(labels = function(b) scales::label_wrap(12)(unname(etiq_var[b])), position = "top") +
  scale_y_discrete(labels = function(b) scales::label_wrap(16)(unname(etiq_var[b]))) +
  labs(title = paste("Corrélations entre variables (", METHODE_CORR, ")", sep = ""), x = NULL, y = NULL) +
  theme_projet() + theme(panel.grid = element_blank())
sauver_fig(p_cor, "04_correlations", 7.5, 6)

# ---- 4. Ecarts jour / nuit (zones fiables les deux periodes, test des rangs signes) ---------------
large <- fiables |> select(PULocationID, periode, all_of(VARIABLES_CANDIDATES)) |>
  pivot_wider(names_from = periode, values_from = all_of(VARIABLES_CANDIDATES), names_glue = "{.value}__{periode}") |>
  drop_na()
ecarts <- bind_rows(lapply(VARIABLES_CANDIDATES, function(v) {
  j <- large[[paste0(v, "__jour")]]; n <- large[[paste0(v, "__nuit")]]
  tibble(variable = v, n_zones = length(j), mediane_jour = median(j), mediane_nuit = median(n),
         ecart_median_nuit_moins_jour = median(n - j), pct_zones_nuit_superieur = round(100 * mean(n > j), 1),
         p_wilcoxon = suppressWarnings(wilcox.test(n, j, paired = TRUE)$p.value))
}))
ecrire_csv(ecarts, "ecarts_jour_nuit.csv")

# ---- 5. Selection des variables : eliminer d'abord les variables constantes ------------------------
# Une variable constante a un ecart type nul et provoque des NA dans scale().
variances_initiales <- vapply(fiables[VARIABLES_CANDIDATES], sd, numeric(1), na.rm = TRUE)
variables_valides <- names(variances_initiales)[is.finite(variances_initiales) & variances_initiales > 1e-12]
if (length(variables_valides) < 2) stop("Pas assez de variables non constantes pour le clustering.")
if (length(variables_valides) < MIN_VARIABLES)
  warning("Moins de MIN_VARIABLES variables exploitables apres elimination des constantes.")

cabs <- abs(cm); retenues <- variables_valides
motif <- setNames(rep("retiree : variance nulle", length(VARIABLES_CANDIDATES)), VARIABLES_CANDIDATES)
motif[retenues] <- "retenue"
repeat {
  sub <- cabs[retenues, retenues, drop = FALSE]; diag(sub) <- 0
  sub[!is.finite(sub)] <- 0
  if (length(retenues) <= min(MIN_VARIABLES, length(variables_valides)) || max(sub) <= SEUIL_CORR) break
  idx <- which(sub == max(sub), arr.ind = TRUE)[1, ]
  a <- rownames(sub)[idx[1]]; b <- colnames(sub)[idx[2]]
  retire <- if (mean(sub[a, ]) >= mean(sub[b, ])) a else b
  garde  <- if (retire == a) b else a
  motif[retire] <- sprintf("retiree : |r| = %.2f avec %s", max(sub), garde)
  retenues <- setdiff(retenues, retire)
}
sub <- cabs[retenues, retenues, drop = FALSE]; diag(sub) <- 0
sub[!is.finite(sub)] <- 0
if (length(retenues) <= MIN_VARIABLES && max(sub) > SEUIL_CORR)
  message(sprintf("ATTENTION : redondance residuelle (|r| max = %.2f entre variables retenues) : %d variables conservees (MIN_VARIABLES). A discuter dans le rapport.",
                  max(sub), length(retenues)))

# ---- 6. Transformation des variables asymetriques puis standardisation ------------------------------
X <- fiables[retenues]
asym_avant <- vapply(X, asymetrie, numeric(1))
transfo <- ifelse(asym_avant > SEUIL_ASYM & vapply(X, min, numeric(1)) >= 0, "log1p", "aucune")
Xt <- X
for (v in names(transfo)[transfo == "log1p"]) Xt[[v]] <- log1p(X[[v]])
asym_apres <- vapply(Xt, asymetrie, numeric(1))
mu <- colMeans(Xt); sdv <- apply(Xt, 2, sd)
if (any(!is.finite(sdv) | sdv <= 1e-12)) stop("Une variable transformee est constante. Revoir la selection.")
Z <- as.data.frame(scale(Xt))
if (any(!is.finite(as.matrix(Z)))) stop("La standardisation a cree des valeurs non finies.")

tab_var <- tibble(variable = VARIABLES_CANDIDATES, statut = ifelse(VARIABLES_CANDIDATES %in% retenues, "retenue", "retiree"),
                  motif = unname(motif[VARIABLES_CANDIDATES])) |>
  left_join(tibble(variable = retenues, asymetrie_avant = round(asym_avant, 3), transformation = unname(transfo),
                   asymetrie_apres = round(asym_apres, 3), moyenne_apres_transfo = unname(mu), ecart_type_apres_transfo = unname(sdv)),
            by = "variable")
ecrire_csv(tab_var, "variables_retenues.csv")

scaled <- bind_cols(fiables[c("id_profil", "PULocationID", "periode")], Z)
ecrire_csv(scaled, "zone_profiles_scaled.csv")

# ---- 7. ACP (visualisation uniquement) -----------------------------------------------------------------
acp <- prcomp(Z)
var_expl <- summary(acp)$importance["Proportion of Variance", ]
ecrire_csv(bind_cols(fiables["id_profil"], PC1 = acp$x[, 1], PC2 = acp$x[, 2]), "pca_coords.csv")
ecrire_csv(tibble(composante = names(var_expl), part_variance = round(unname(var_expl), 4)), "pca_variance.csv")
ecrire_csv(as.data.frame(acp$rotation[, 1:2]) |> tibble::rownames_to_column("variable"), "pca_loadings.csv")

p_acp <- bind_cols(fiables[c("id_profil", "periode")], PC1 = acp$x[, 1], PC2 = acp$x[, 2]) |>
  ggplot(aes(PC1, PC2, colour = periode, shape = periode)) +
  geom_point(size = 2, alpha = .8) +
  scale_colour_manual(values = COUL_PERIODE, name = NULL) + scale_shape_manual(values = formes_periode, name = NULL) +
  labs(title = "Projection ACP des profils zone × période",
       subtitle = "Visualisation seulement : le clustering est fait sur les variables standardisées",
       x = sprintf("PC1 (%.0f %% de la variance)", 100 * var_expl[1]), y = sprintf("PC2 (%.0f %%)", 100 * var_expl[2])) +
  theme_projet()
sauver_fig(p_acp, "04_acp_periode", 7, 5.5)

cat("\n=== Variables ===\n"); print(as.data.frame(tab_var), row.names = FALSE)
cat("\n=== Ecarts jour / nuit (nuit - jour) ===\n"); print(as.data.frame(ecarts |> mutate(across(where(is.numeric), ~ round(.x, 4)))), row.names = FALSE)
message("\n04_exploration termine.")
