# =============================================================================
# 08_jour_nuit.R : evolution des profils entre le jour et la nuit (section 7)
# Un modele unique (METHODE_REFERENCE) a ete ajuste sur les profils des deux periodes
# a l'etape 5/6, donc les etiquettes de groupes sont comparables.
# Sorties : transitions, pourcentage de zones qui changent de groupe, et
# Mobility Shift Score (MSS) = distance euclidienne entre les vecteurs standardises
# de jour et de nuit, calcule meme pour les zones qui ne changent pas de groupe.
# =============================================================================
source("config.R"); set.seed(SEED)
charger_packages(c("dplyr", "tidyr", "readr"))

scaled <- lire_csv("zone_profiles_scaled.csv")
vars <- lire_csv("variables_retenues.csv") |> filter(statut == "retenue") |> pull(variable)
profils <- lire_csv("zone_profiles.csv")

if (METHODE_REFERENCE == "EM") {
  cl <- lire_csv("clusters_EM.csv") |> transmute(id_profil, PULocationID, periode, cluster = as.character(cluster_EM), prob_max)
  noms <- NOMS_PROFILS_EM; prefixe <- "Profil"
} else {
  cl <- lire_csv("clusters_DBSCAN.csv") |>
    transmute(id_profil, PULocationID, periode, cluster = ifelse(cluster_DBSCAN == 0, "bruit", as.character(cluster_DBSCAN)), prob_max = NA_real_)
  noms <- NOMS_PROFILS_DBSCAN; prefixe <- "Groupe"
}
message("Methode de reference : ", METHODE_REFERENCE)
cl$methode <- METHODE_REFERENCE
ecrire_csv(cl, "clusters_reference.csv")

# ---- Zones avec deux profils fiables ------------------------------------------------------------------------------------------
larges <- cl |> select(PULocationID, periode, cluster, prob_max) |>
  pivot_wider(names_from = periode, values_from = c(cluster, prob_max), names_glue = "{.value}_{periode}")
n_au_moins_un <- nrow(larges)
larges <- larges |> filter(!is.na(cluster_jour), !is.na(cluster_nuit))
if (nrow(larges) == 0) stop("Aucune zone ne possede deux profils fiables. Revoir MIN_TRAJETS et la collecte.")
n_exclues <- n_au_moins_un - nrow(larges)

# ---- MSS : distance entre vecteurs standardises jour / nuit ------------------------------------------------------------------------
Zj <- scaled |> filter(periode == "jour") |> select(PULocationID, all_of(vars))
Zn <- scaled |> filter(periode == "nuit") |> select(PULocationID, all_of(vars))
m <- inner_join(Zj, Zn, by = "PULocationID", suffix = c("_jour", "_nuit")) |> filter(PULocationID %in% larges$PULocationID)
diffs <- vapply(vars, function(v) m[[paste0(v, "_nuit")]] - m[[paste0(v, "_jour")]], numeric(nrow(m)))
diffs <- matrix(diffs, nrow = nrow(m), dimnames = list(NULL, vars))
d2 <- diffs^2
mss <- tibble(PULocationID = m$PULocationID, MSS = sqrt(rowSums(d2)),
              variable_principale = vars[max.col(d2, ties.method = "first")],
              contribution_principale_pct = ifelse(rowSums(d2) > 0,
                round(100 * apply(d2, 1, max) / pmax(rowSums(d2), .Machine$double.eps), 1), 0))
mss <- bind_cols(mss, as_tibble(round(diffs, 4)) |> rename_with(~ paste0("diff_", .x)))

zj <- larges |>
  left_join(mss, by = "PULocationID") |>
  left_join(profils |> distinct(PULocationID, zone, borough, service_zone), by = "PULocationID") |>
  mutate(change = cluster_jour != cluster_nuit, MSS = round(MSS, 4),
         rang_MSS = rank(-MSS, ties.method = "first")) |>
  select(PULocationID, zone, borough, service_zone, cluster_jour, cluster_nuit, change,
         prob_max_jour, prob_max_nuit, MSS, rang_MSS, variable_principale, contribution_principale_pct, starts_with("diff_"))
ecrire_csv(zj |> arrange(PULocationID), "zones_jour_nuit.csv")
ecrire_csv(zj |> arrange(rang_MSS) |> select(rang_MSS, PULocationID, zone, borough, cluster_jour, cluster_nuit,
                                              MSS, variable_principale, contribution_principale_pct), "mss_classement.csv")

# ---- Matrice de transitions ----------------------------------------------------------------------------------------------------------------
trans <- zj |> dplyr::count(cluster_jour, cluster_nuit, name = "n_zones") |>
  group_by(cluster_jour) |> mutate(pct_ligne = round(100 * n_zones / sum(n_zones), 1)) |> ungroup()
ecrire_csv(trans, "matrice_transitions.csv")
ecrire_csv(as.data.frame.matrix(table(Jour = zj$cluster_jour, Nuit = zj$cluster_nuit)) |> tibble::rownames_to_column("jour_vers_nuit"),
           "matrice_transitions_large.csv")

par_boro <- zj |> group_by(borough) |> summarise(n_zones = n(), pct_changent = round(100 * mean(change), 1),
                                                 MSS_median = round(median(MSS), 3), .groups = "drop") |> arrange(desc(n_zones))
ecrire_csv(par_boro, "changements_par_arrondissement.csv")

# ---- Resume ----------------------------------------------------------------------------------------------------------------------------------------
resume <- c(
  sprintf("Methode de reference : %s", METHODE_REFERENCE),
  sprintf("Zones avec au moins un profil fiable : %d | avec deux profils fiables (analysees) : %d | exclues (profil non fiable ou absent une periode) : %d",
          n_au_moins_un, nrow(zj), n_exclues),
  sprintf("Zones qui changent de groupe entre le jour et la nuit : %d (%.1f %%)", sum(zj$change), 100 * mean(zj$change)),
  sprintf("MSS : mediane %.2f | 3e quartile %.2f | maximum %.2f", median(zj$MSS), quantile(zj$MSS, .75), max(zj$MSS)),
  sprintf("MSS median des zones qui changent de groupe : %.2f | qui restent dans le meme groupe : %.2f",
          if (any(zj$change)) median(zj$MSS[zj$change]) else NA_real_,
          if (any(!zj$change)) median(zj$MSS[!zj$change]) else NA_real_),
  sprintf("Zones qui restent dans le meme groupe avec un MSS superieur au 3e quartile : %d", sum(!zj$change & zj$MSS > quantile(zj$MSS, .75))))
writeLines(resume, file.path(OUT_DIR, "resume_jour_nuit.txt"))
cat("\n=== Jour / nuit ===\n"); cat(resume, sep = "\n")
cat("\nMatrice de transitions (lignes = groupe de jour, colonnes = groupe de nuit) :\n")
print(table(Jour = zj$cluster_jour, Nuit = zj$cluster_nuit))
cat("\nTop 10 MSS :\n"); print(as.data.frame(head(zj |> arrange(rang_MSS) |> select(PULocationID, zone, cluster_jour, cluster_nuit, MSS, variable_principale), 10)), row.names = FALSE)
message("\n08_jour_nuit termine.")