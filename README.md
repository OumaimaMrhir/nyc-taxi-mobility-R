# NYC Taxi Mobility Intelligence : pipeline en R

Projet de fouille de données avancée (Master 2 Informatique décisionnelle) : profils de mobilité des zones
de New York (taxis jaunes, NYC TLC, janvier 2025), clustering **EM** (mclust) et **DBSCAN** (dbscan),
puis évolution des profils entre le jour et la nuit (**Mobility Shift Score**).
Ce code suit pas à pas le document « NYC Taxi Mobility Intelligence Pipeline ».

## Prérequis

R 4.2 ou plus récent (RStudio conseillé). Packages :

```r
install.packages(c("arrow", "dplyr", "tidyr", "lubridate", "readr", "ggplot2",
                   "mclust", "dbscan", "cluster", "sf", "scales", "vctrs"))
```

`arrow` sert à lire le fichier Parquet et à écrire `taxi_cleaned.parquet`.
Sans lui, la lecture du Parquet échoue (mais le mode test fonctionne et la table nettoyée est alors écrite en `.rds`).

## Lancer

Depuis la **racine du projet** (dans RStudio : `setwd("chemin/vers/nyc_taxi_R")`) :

```r
source("run_all.R")      # ou en terminal : Rscript run_all.R
```

ou script par script, dans l'ordre. `01_collecte.R` télécharge les 3 fichiers officiels dans `data/`
(trajets Parquet, correspondance des zones, shapefile). Si le dézippage échoue, extraire `taxi_zones.zip`
à la main dans `data/taxi_zones/`. Les cartes (script 09) sont simplement ignorées si le shapefile manque.

Tous les paramètres (seuils, plages de G, eps, noms des profils...) sont dans **`config.R`**. Graine fixée (`SEED`).

## Correspondance avec le document

| Document | Script | Sorties principales |
|---|---|---|
| Étape 1, exploration | `01_collecte.R` | `exploration_schema.csv`, `exploration_resume.csv` |
| Étape 2, nettoyage et qualité | `02_nettoyage.R` | `journal_qualite.csv`, `taxi_cleaned.parquet` |
| Étape 3, table zone × période | `03_features.R` | `zone_profiles.csv`, `zones_non_fiables.csv` |
| Étape 4, exploration et mise à l'échelle | `04_exploration.R` | `variables_retenues.csv`, `zone_profiles_scaled.csv`, `ecarts_jour_nuit.csv`, figures 04 |
| Étape 5, EM | `05_EM.R` | `clusters_EM.csv`, `EM_bic_par_G.csv`, `profils_clusters_EM.csv` |
| Étape 6, DBSCAN | `06_DBSCAN.R` | `clusters_DBSCAN.csv`, `DBSCAN_grille.csv`, `profils_clusters_DBSCAN.csv` |
| Étape 7, évaluation comparative | `07_comparaison.R` | `comparaison_EM_DBSCAN.csv` / `.md`, `stabilite_bootstrap.csv` |
| Section 7, jour / nuit | `08_jour_nuit.R` | `matrice_transitions.csv`, `mss_classement.csv`, `zones_jour_nuit.csv`, `resume_jour_nuit.txt` |
| Section 8, visualisations | `09_visualisations.R` | ACP, cartes jour/nuit, transitions, classement MSS, fiches d'identité (`figures/`) |

## Ce qu'il reste à faire à la main après les résultats

1. **Lire** `profils_clusters_EM.csv` et `05_EM_profils.png`, puis nommer les profils dans `config.R`
   (`NOMS_PROFILS_EM`, `NOMS_PROFILS_DBSCAN`). Le document demande de nommer les profils seulement après lecture des résultats.
2. **Choisir G** : le script propose le G du BIC, mais le choix final tient aussi à la stabilité et à l'interprétabilité
   (`EM_bic_par_G.csv`). Fixer `G_EM` dans `config.R` si besoin.
3. **Vérifier eps** de DBSCAN sur `06_DBSCAN_kdistance.png` et `06_DBSCAN_grille.png`. Le choix automatique n'est qu'un point de départ
   (fixer `DBSCAN_EPS` et `DBSCAN_MINPTS` si besoin).
4. Relancer `run_all.R`, puis rédiger le rapport à partir des tableaux et figures.

## Points à discuter dans le rapport

- **Redondance des variables** : `distance_moyenne_km` et `taux_trajets_longs` sont quasi identiques, et `diversite_destinations`
  dépend fortement du volume de trajets (une entropie estimée sur peu de trajets est biaisée vers le bas). Le script retire les
  redondances au-dessus de `SEUIL_CORR` mais ne descend jamais sous `MIN_VARIABLES` variables et le signale.
- **Silhouette de DBSCAN** : calculée hors bruit. `07_comparaison.R` calcule aussi celle d'EM sur les mêmes points pour une comparaison honnête.
- **Stabilité d'EM** : si l'ajustement échoue sur certains sous-échantillons (groupe trop petit), la table l'indique.
- **Cartes** : au-delà de 3 profils, la distinction repose sur la couleur seule. Les noms et la palette sont à choisir avec soin pour le rapport.
- Limites : un seul mois, taxis jaunes seulement, nombre de trajets différent de la demande réelle.

## Mode test (données simulées)

```bash
NYC_TEST=1 Rscript tests/simuler_donnees.R     # génère de faux trajets au même schéma
NYC_TEST=1 Rscript run_all.R                   # résultats dans outputs_test/ et figures_test/
```

Sur Windows (PowerShell) : `$env:NYC_TEST="1"; Rscript run_all.R`. Les résultats du mode test n'ont **aucune valeur scientifique**.
