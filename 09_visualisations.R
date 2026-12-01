# =============================================================================
# 09_visualisations.R : figures finales reproductibles (section 8 du document)
#  - ACP coloree par cluster EM ; ACP DBSCAN avec le bruit
#  - cartes des zones TLC par profil (jour / nuit), pour EM et DBSCAN
#  - matrice des transitions, classement et carte du Mobility Shift Score
#  - fiches "identite de mobilite" de quelques zones
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr", "ggplot2", "sf"))

scaled   <- lire_csv("zone_profiles_scaled.csv")
vars     <- lire_csv("variables_retenues.csv") |> filter(statut == "retenue") |> pull(variable)
profils  <- lire_csv("zone_profiles.csv")
pca      <- lire_csv("pca_coords.csv"); pcv <- lire_csv("pca_variance.csv")
em       <- lire_csv("clusters_EM.csv"); db <- lire_csv("clusters_DBSCAN.csv")
zj       <- lire_csv("zones_jour_nuit.csv"); trans <- lire_csv("matrice_transitions.csv")
ref      <- lire_csv("clusters_reference.csv")
ref_noms <- if (METHODE_REFERENCE == "EM") NOMS_PROFILS_EM else NOMS_PROFILS_DBSCAN
ref_pref <- if (METHODE_REFERENCE == "EM") "Profil" else "Groupe"
ax <- c(sprintf("PC1 (%.0f %% de la variance)", 100 * pcv$part_variance[1]), sprintf("PC2 (%.0f %%)", 100 * pcv$part_variance[2]))
sans_axes <- theme(axis.text = element_blank(), axis.title = element_blank(), panel.grid = element_blank())

# ---- 1. ACP coloree par cluster EM -----------------------------------------------------------------------------------------------------------------
d <- pca |> left_join(em |> select(id_profil, periode, cluster_EM), by = "id_profil") |>
  mutate(etiq = etiquette_cluster(cluster_EM, NOMS_PROFILS_EM, "Profil"))
pal_em <- palette_clusters(em$cluster_EM, NOMS_PROFILS_EM, "Profil")
p <- ggplot(d, aes(PC1, PC2, colour = etiq, shape = periode)) +
  geom_point(size = 2.2, alpha = .85) +
  scale_colour_manual(values = pal_em, breaks = names(pal_em), name = NULL) +
  scale_shape_manual(values = formes_periode, name = NULL) +
  labs(title = sprintf("Profils de mobilité : clusters EM (G = %d)", length(pal_em)),
       subtitle = "Projection ACP des profils zone × période ; rond = jour, triangle = nuit", x = ax[1], y = ax[2]) +
  theme_projet() +
  guides(colour = guide_legend(ncol = 2, byrow = TRUE, order = 1),
         shape = guide_legend(nrow = 1, order = 2)) +
  theme(legend.box = "vertical", legend.text = element_text(size = 9))
sauver_fig(p, "09_acp_EM", 10, 7.5)

# ---- 2. ACP DBSCAN avec le bruit --------------------------------------------------------------------------------------------------------------------
d <- pca |> left_join(db |> select(id_profil, periode, cluster_DBSCAN, bruit), by = "id_profil") |>
  mutate(etiq = etiquette_cluster(cluster_DBSCAN, NOMS_PROFILS_DBSCAN, "Groupe"),
         forme = ifelse(bruit, "bruit", periode))
pal_db <- palette_clusters(db$cluster_DBSCAN, NOMS_PROFILS_DBSCAN, "Groupe")
p <- ggplot(d, aes(PC1, PC2, colour = etiq, shape = forme)) +
  geom_point(data = filter(d, bruit), size = 2.2, alpha = .9) +
  geom_point(data = filter(d, !bruit), size = 2.2, alpha = .85) +
  scale_colour_manual(values = pal_db, breaks = names(pal_db), name = NULL) +
  scale_shape_manual(values = c(formes_periode, bruit = 4), breaks = c("jour", "nuit", "bruit"),
                     labels = c("jour", "nuit", "bruit (non affecté)"), name = NULL) +
  labs(title = sprintf("Profils de mobilité : groupes DBSCAN (%d groupes, %.1f %% de bruit)",
                       length(setdiff(unique(db$cluster_DBSCAN), 0)), 100 * mean(db$bruit)),
       subtitle = "Projection ACP ; les croix grises sont les profils isolés, pas forcément des anomalies", x = ax[1], y = ax[2]) +
  theme_projet()
sauver_fig(p, "09_acp_DBSCAN", 8, 6)

# ---- 3. Cartes (necessitent le shapefile des zones TLC) -----------------------------------------------------------------------------------
shp_path <- chemin_shapefile()
cartes_ok <- !is.na(shp_path)
if (!cartes_ok) {
  message("Shapefile introuvable dans ", F_SHAPE_DIR, " : cartes ignorees (lancer 01_collecte.R ou extraire taxi_zones.zip).")
} else {
  shp <- st_read(shp_path, quiet = TRUE) |> select(LocationID)
  grille_zp <- expand_grid(LocationID = sort(unique(shp$LocationID)), periode = factor(c("jour", "nuit"), levels = c("jour", "nuit")))
  etiq_periode <- as_labeller(c(jour = "Jour (6 h - 18 h)", nuit = "Nuit (18 h - 6 h)"))
  cap_nc <- sprintf("Gris clair : zone non classée (moins de %d trajets sur la période, ou absente).", MIN_TRAJETS)

  carte_profils <- function(cl, col, noms, prefixe, titre) {
    pal <- palette_clusters(cl[[col]], noms, prefixe)
    tab <- grille_zp |> left_join(cl |> transmute(LocationID = PULocationID, periode = factor(periode, levels = c("jour", "nuit")),
                                                   etiq = etiquette_cluster(.data[[col]], noms, prefixe)),
                                  by = c("LocationID", "periode"))
    geo <- left_join(shp, tab, by = "LocationID", relationship = "many-to-many")
    ggplot(geo) + geom_sf(aes(fill = etiq), colour = "white", linewidth = .08) +
      facet_wrap(~periode, labeller = etiq_periode) +
      scale_fill_manual(values = pal, breaks = names(pal), na.value = COUL_NON_CLASSEE, name = NULL) +
      labs(title = titre, caption = cap_nc) + theme_projet() + sans_axes
  }
  sauver_fig(carte_profils(em |> mutate(PULocationID = PULocationID), "cluster_EM", NOMS_PROFILS_EM, "Profil",
                           "Carte des profils de mobilité (EM)"), "09_carte_EM", 11, 6)
  sauver_fig(carte_profils(db, "cluster_DBSCAN", NOMS_PROFILS_DBSCAN, "Groupe",
                           "Carte des groupes de mobilité (DBSCAN, bruit en gris foncé)"), "09_carte_DBSCAN", 11, 6)

  # Carte du Mobility Shift Score
  geo <- left_join(shp, zj |> select(LocationID = PULocationID, MSS), by = "LocationID")
  p <- ggplot(geo) + geom_sf(aes(fill = MSS), colour = "white", linewidth = .08) +
    scale_fill_gradient(low = SEQ_BAS, high = SEQ_HAUT, na.value = COUL_NON_CLASSEE, name = "MSS") +
    labs(title = "Mobility Shift Score : zones qui changent le plus entre le jour et la nuit",
         subtitle = "Distance euclidienne entre les profils standardisés de jour et de nuit",
         caption = "Gris clair : zone sans deux profils fiables.") + theme_projet() + sans_axes +
    theme(legend.position = "right")
  sauver_fig(p, "09_carte_MSS", 8, 6.5)
}

# ---- 4. Matrice des transitions -----------------------------------------------------------------------------------------------------------------
tr <- trans |> mutate(j = etiquette_cluster(cluster_jour, ref_noms, ref_pref), n = etiquette_cluster(cluster_nuit, ref_noms, ref_pref))
ordre_j <- unique(tr$j[order(suppressWarnings(as.numeric(tr$cluster_jour)))])
ordre_n <- unique(etiquette_cluster(sort(unique(c(tr$cluster_jour, tr$cluster_nuit))), ref_noms, ref_pref))
tr <- tr |> mutate(j = factor(j, levels = rev(ordre_j)), n = factor(n, levels = ordre_n), meme = cluster_jour == cluster_nuit)
p <- ggplot(tr, aes(n, j, fill = pct_ligne)) +
  geom_tile(colour = "white", linewidth = 1) +
  geom_tile(data = filter(tr, meme), fill = NA, colour = "#191919", linewidth = .9) +
  geom_text(aes(label = n_zones, colour = ifelse(pct_ligne >= 55, "clair", "fonce")), size = 3.8) +
  scale_colour_manual(values = c(fonce = "#191919", clair = "#ffffff"), guide = "none") +
  scale_fill_gradient(low = SEQ_BAS, high = SEQ_HAUT, name = "% de la ligne", limits = c(0, 100)) +
  scale_x_discrete(position = "top", labels = scales::label_wrap(17)) +
  scale_y_discrete(labels = scales::label_wrap(27)) +
  labs(title = sprintf("Transitions de profil entre le jour et la nuit (%s)", METHODE_REFERENCE),
       subtitle = sprintf("Nombre de zones ; cadre noir : même profil jour et nuit\n%.1f %% des zones changent de profil", 100 * mean(zj$change)),
       x = "Profil de nuit", y = "Profil de jour") +
  theme_projet() + theme(panel.grid = element_blank(), legend.position = "right",
                         axis.text.x = element_text(size = 9, hjust = .5),
                         axis.text.y = element_text(size = 10))
sauver_fig(p, "09_transitions", 11, 7)

# ---- 5. Classement MSS ------------------------------------------------------------------------------------------------------------------------------------
top <- zj |> arrange(rang_MSS) |> head(15) |> mutate(nom = sprintf("%s (%s)", zone, borough))
p <- ggplot(top, aes(MSS, reorder(nom, MSS))) +
  geom_col(fill = PAL[1], width = .7) +
  geom_text(aes(label = sprintf("%.2f", MSS)), hjust = -.15, size = 3.4, colour = "#191919") +
  scale_x_continuous(expand = expansion(mult = c(0, .12))) +
  labs(title = "Les 15 zones qui changent le plus entre le jour et la nuit",
       subtitle = "Mobility Shift Score (variables standardisées)", x = "MSS", y = NULL) + theme_projet()
sauver_fig(p, "09_classement_MSS", 8, 5.5)

# ---- 6. Fiche "identite de mobilite" d'une zone ------------------------------------------------------------------------------------------------
fmt_val <- function(v, x) ifelse(grepl("^taux", v), sprintf("%.1f %%", 100 * x), sprintf("%.2f", x))
fiche_zone <- function(id) {
  z <- zj |> filter(PULocationID == id)
  if (nrow(z) == 0) { message("Zone ", id, " : pas de deux profils fiables, fiche ignoree."); return(invisible(NULL)) }
  g <- function(tab, per) tab |> filter(PULocationID == id, periode == per)
  vj <- g(scaled, "jour"); vn <- g(scaled, "nuit"); oj <- g(profils, "jour"); on <- g(profils, "nuit")
  df <- tibble(variable = vars, z_jour = unlist(vj[vars]), z_nuit = unlist(vn[vars]),
               val_jour = unlist(oj[vars]), val_nuit = unlist(on[vars])) |>
    mutate(delta2 = (z_nuit - z_jour)^2,
           contrib = if (sum(delta2) > 0) delta2 / sum(delta2) else rep(0, length(delta2)),
           etiq = sprintf("%s\njour %s | nuit %s", ETIQ_VAR[variable], fmt_val(variable, val_jour), fmt_val(variable, val_nuit)),
           principal = contrib > 0 & contrib == max(contrib))
  df$etiq <- factor(df$etiq, levels = df$etiq[order(df$contrib)])
  xtxt <- max(df$z_jour, df$z_nuit) + .5     # colonne de texte a droite des points
  prob <- ifelse(is.na(c(z$prob_max_jour, z$prob_max_nuit)), "",
                 sprintf(" (p = %.2f)", c(z$prob_max_jour, z$prob_max_nuit)))
  sous <- sprintf("Jour : %s%s\nNuit : %s%s\nMSS = %.2f (rang %d sur %d)",
                  etiquette_cluster(z$cluster_jour, ref_noms, ref_pref), prob[1],
                  etiquette_cluster(z$cluster_nuit, ref_noms, ref_pref), prob[2],
                  z$MSS, z$rang_MSS, nrow(zj))
  p <- ggplot(df, aes(y = etiq)) +
    geom_vline(xintercept = 0, colour = "#cfcfcf") +
    geom_segment(aes(x = z_jour, xend = z_nuit, yend = etiq), colour = "#8a8a8a", linewidth = 1) +
    geom_point(aes(x = z_jour, colour = "jour", shape = "jour"), size = 3.6) +
    geom_point(aes(x = z_nuit, colour = "nuit", shape = "nuit"), size = 3.6) +
    geom_text(aes(x = xtxt, label = sprintf("%.0f %% du changement", 100 * contrib), fontface = ifelse(principal, "bold", "plain")),
              hjust = 0, size = 3.3, colour = "#191919") +
    scale_colour_manual(values = c(jour = PAL[1], nuit = PAL[2]), name = NULL) +
    scale_shape_manual(values = c(jour = 16, nuit = 17), name = NULL) +
    coord_cartesian(xlim = c(min(df$z_jour, df$z_nuit) - .3, xtxt + 2.8)) +
    labs(title = sprintf("Carte d'identité de mobilité : %s", z$zone), subtitle = sous,
         x = "Valeur standardisée (écarts-types par rapport à la moyenne des profils)", y = NULL,
         caption = "Mesures observées en janvier 2026. Description des écarts mesurés, sans explication causale.") +
    theme_projet()
  sauver_fig(p, sprintf("09_fiche_zone_%03d", id), 10.5, 6.2)
  invisible(p)
}

zones_fiches <- FICHES_ZONES
if (is.null(zones_fiches)) {
  actives <- profils |> group_by(PULocationID) |> summarise(n = sum(n_trajets), .groups = "drop") |> arrange(desc(n)) |> head(20)
  stable <- zj |> filter(PULocationID %in% actives$PULocationID) |> arrange(MSS) |> head(1)
  zones_fiches <- unique(c(zj$PULocationID[zj$rang_MSS <= 3], stable$PULocationID))
}
for (z in zones_fiches) fiche_zone(z)
message("\n09_visualisations termine. Figures dans ", FIG_DIR, "/")
