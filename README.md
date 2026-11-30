# 🚕 NYC Taxi Mobility Intelligence Pipeline

Un pipeline de fouille de données pour les trajets de taxis jaunes de New York, réalisé en **R** (clustering EM et DBSCAN, analyse jour/nuit).

## 📖 Présentation du projet

Ce projet propose un pipeline complet, de bout en bout, pour analyser la mobilité des zones de New York. Il couvre la collecte des données officielles, le nettoyage, la construction de profils de mobilité par zone et par période (jour ou nuit), le clustering avec deux méthodes (EM et DBSCAN), leur comparaison, puis l'étude du changement de profil d'une zone entre le jour et la nuit grâce au **Mobility Shift Score**. Les résultats sont restitués sous forme de tableaux, de figures, de cartes et de fiches de mobilité par zone.

Projet du cours **Fouille de données avancée** (Master 2 IDEAL, Université de Lorraine, Metz).

## 🛠️ Technologies utilisées

- **Traitement des données** : R 4.2+ (`dplyr`, `tidyr`, `lubridate`, `readr`)
- **Format de stockage** : Apache Parquet (données sources) et CSV (résultats)
- **Clustering** : `mclust` (EM, mélange de gaussiennes) et `dbscan` (DBSCAN)
- **Évaluation** : `cluster` (silhouette), indices Davies-Bouldin et Calinski-Harabasz, ARI, NMI, bootstrap
- **Visualisation** : `ggplot2`, `scales`, `sf` (cartes)
- **Lecture Parquet** : `arrow`
- **Source des données** : NYC TLC Trip Record Data (taxis jaunes, janvier 2025)

## 🏗️ Architecture du projet

```
Données officielles NYC TLC (Parquet, CSV, shapefile)
        │
        ▼
01 Collecte ─► 02 Nettoyage ─► 03 Profils zone x période
                                      │
                                      ▼
                            04 Exploration et préparation
                                      │
                      ┌───────────────┴───────────────┐
                      ▼                               ▼
                 05 EM (mclust)                06 DBSCAN (dbscan)
                      └───────────────┬───────────────┘
                                      ▼
                          07 Comparaison EM / DBSCAN
                                      ▼
                  08 Analyse jour/nuit et Mobility Shift Score
                                      ▼
                       09 Figures finales et fiches de zone
```

Chaque étape est un script R autonome qui lit les résultats de la précédente et écrit les siens dans `outputs/` et `figures/`.

## 🚀 Détail des étapes du projet

Chaque étape est un script indépendant, ce qui permet de l'exécuter et de la tester séparément.

### 1. `01_collecte.R` : Collecte et exploration initiale

- **Utilité** : point d'entrée du pipeline, il récupère les données officielles.
- **Fonctions clés** :
  - Télécharge les trajets (Parquet), la table de correspondance des zones et le shapefile.
  - Décompresse le shapefile et vérifie la présence des fichiers.
  - Décrit le schéma des données et leur volume.
- **Sorties** : `outputs/exploration_schema.csv` et `outputs/exploration_resume.csv`

### 2. `02_nettoyage.R` : Nettoyage et qualité

- **Utilité** : assurer la qualité des données avant toute modélisation.
- **Fonctions clés** :
  - Applique des règles de nettoyage successives (durées absurdes, distances impossibles, zones inconnues, trajets hors période).
  - Convertit les distances de miles en kilomètres.
  - Enregistre dans un journal combien de trajets sont retirés à chaque règle.
- **Sorties** : `outputs/journal_qualite.csv` et les trajets nettoyés (`outputs/taxi_cleaned`)

### 3. `03_features.R` : Profils de mobilité zone x période

- **Utilité** : transformer des millions de trajets en une table analysable, une ligne par zone et par période.
- **Fonctions clés** :
  - Sépare le jour (06h00 à 17h59) et la nuit (18h00 à 05h59).
  - Calcule cinq variables : trajets par heure, distance moyenne, durée moyenne, taux de trajets longs (plus de 10 km) et diversité des destinations (entropie normalisée).
  - Marque comme non fiables les profils de moins de 30 trajets.
- **Sorties** : `outputs/zone_profiles.csv` et `outputs/zones_non_fiables.csv`

### 4. `04_exploration.R` : Exploration et préparation

- **Utilité** : préparer les données pour le clustering et choisir les variables.
- **Fonctions clés** :
  - Statistiques descriptives et distributions.
  - Transformation logarithmique des variables asymétriques puis standardisation.
  - Corrélations de Spearman et retrait des variables redondantes.
  - ACP, utilisée uniquement pour la visualisation.
- **Sorties** : `stats_descriptives.csv`, `correlations.csv`, `variables_retenues.csv`, `zone_profiles_scaled.csv`, `pca_coords.csv`, `pca_variance.csv`, `pca_loadings.csv`, `ecarts_jour_nuit.csv` et les figures `04_*`

### 5. `05_EM.R` : Clustering EM

- **Utilité** : regrouper les zones en profils de mobilité avec un modèle de mélange de gaussiennes.
- **Fonctions clés** :
  - Ajuste des modèles de 2 à 6 composantes et retient le meilleur selon le critère BIC.
  - Teste la stabilité par plusieurs initialisations aléatoires.
  - Décrit chaque profil par ses valeurs moyennes.
- **Sorties** : `EM_bic_par_G.csv`, `clusters_EM.csv`, `profils_clusters_EM.csv`, `modele_EM.rds` et les figures `05_*`

### 6. `06_DBSCAN.R` : Clustering DBSCAN

- **Utilité** : second regroupement, par densité, qui isole aussi les zones atypiques.
- **Fonctions clés** :
  - Trace le graphe des distances aux k plus proches voisins pour guider le choix de eps.
  - Explore une grille de eps et minPts.
  - Sélectionne automatiquement les paramètres (silhouette maximale avec au plus 20 % de bruit).
- **Sorties** : `DBSCAN_grille.csv`, `clusters_DBSCAN.csv`, `profils_clusters_DBSCAN.csv`, `modele_DBSCAN.rds` et les figures `06_*`

### 7. `07_comparaison.R` : Évaluation comparative

- **Utilité** : comparer EM et DBSCAN avec plusieurs mesures, sans juger sur un score isolé.
- **Fonctions clés** :
  - Silhouette, Davies-Bouldin, Calinski-Harabasz.
  - Stabilité par bootstrap (50 tirages à 80 %) et nombre d'échecs de l'ajustement.
  - Accord entre les deux méthodes (ARI, NMI) et tableau croisé.
- **Sorties** : `comparaison_EM_DBSCAN.csv`, `comparaison_EM_DBSCAN.md`, `croisement_EM_DBSCAN.csv`, `stabilite_bootstrap.csv` et la figure `07_stabilite`

### 8. `08_jour_nuit.R` : Évolution jour/nuit et Mobility Shift Score

- **Utilité** : mesurer à quel point une zone change de comportement entre le jour et la nuit.
- **Fonctions clés** :
  - Utilise un modèle de référence unique (EM) pour que les profils de jour et de nuit soient comparables.
  - Construit la matrice de transitions entre profils.
  - Calcule le Mobility Shift Score, distance euclidienne entre les profils standardisés de jour et de nuit.
- **Sorties** : `clusters_reference.csv`, `zones_jour_nuit.csv`, `mss_classement.csv`, `matrice_transitions.csv`, `matrice_transitions_large.csv`, `changements_par_arrondissement.csv`, `resume_jour_nuit.txt`

### 9. `09_visualisations.R` : Figures finales

- **Utilité** : produire les visuels du rapport et de la soutenance.
- **Fonctions clés** :
  - ACP colorées par cluster (EM et DBSCAN).
  - Cartes des profils et du Mobility Shift Score (si le shapefile est présent).
  - Diagramme des transitions, classement des zones et fiches d'identité de mobilité par zone.
- **Sorties** : figures `09_*` dans `figures/`

### Fichiers communs

- **`config.R`** : paramètres centralisés (seuils de nettoyage, plages de clusters, noms de dossiers, graine aléatoire `SEED`).
- **`utils.R`** : fonctions partagées (chargement des packages, écriture des fichiers, indices de qualité, thème des figures).
- **`run_all.R`** : exécute les 9 étapes dans l'ordre.
- **`tests/simuler_donnees.R`** : génère de faux trajets pour tester le pipeline sans téléchargement.

## 📊 Résultats produits

- **`outputs/`** : tous les tableaux (profils, clusters, comparaison, transitions, classement des zones).
- **`figures/`** : graphiques et cartes pour le rapport (BIC, k-distance, ACP, cartes, transitions, fiches de zone).
- **`outputs/comparaison_EM_DBSCAN.md`** : synthèse de la comparaison des deux méthodes.

## ⚙️ Comment l'exécuter

### Prérequis

- R 4.2 ou plus récent
- Connexion internet pour le premier lancement (téléchargement des données NYC TLC)
- Packages R :

```r
install.packages(c("dplyr", "tidyr", "lubridate", "readr", "ggplot2",
                   "mclust", "dbscan", "cluster", "sf", "scales",
                   "vctrs", "arrow"))
```

### Lancer l'analyse

1. Cloner le dépôt puis ouvrir un terminal à la racine du projet.
2. **Test rapide** avec des données simulées (sans valeur scientifique) :

```powershell
$env:NYC_TEST="1"
Rscript tests/simuler_donnees.R
Rscript run_all.R
```

3. **Exécution réelle** sur les données officielles :

```powershell
Remove-Item Env:NYC_TEST
Rscript run_all.R
```

Sous Windows, si `Rscript` n'est pas reconnu, utiliser le chemin complet, par exemple `& "C:\Program Files\R\R-4.6.2\bin\Rscript.exe" run_all.R`.

4. Pour exécuter une seule étape, la lancer seule, par exemple `Rscript 05_EM.R`, à condition que les étapes précédentes aient déjà produit leurs fichiers.

Note : les résultats du mode test viennent de données inventées et ne doivent jamais être cités.

## ⚠️ Précautions d'interprétation

- Un score de qualité isolé ne suffit pas à déclarer une méthode meilleure. DBSCAN écarte le bruit, donc ses scores ne portent pas toujours sur les mêmes zones que ceux d'EM.
- L'entropie des destinations dépend du volume de trajets.
- Les zones inconnues (identifiants 264 et 265) sont exclues.

## 👥 Auteurs

Oumaima Mrhir, Master 2 IDEAL, Université de Lorraine, Metz.
