# Validation avant rendu — NYC Taxi Mobility Intelligence (R)

## 1. État du projet

Le pipeline a été exécuté sur Windows avec R 4.6.2, sur les données simulées puis sur les données réelles NYC TLC de janvier 2026. Les deux journaux d'exécution se terminent par `Pipeline termine.` après les neuf étapes. Cette validation informatique ne constitue pas une validation scientifique exhaustive.

## 2. Préparer l'environnement

Installer R (>= 4.2, sous réserve de compatibilité des dépendances) et utiliser VS Code ou RStudio. Depuis la racine du dépôt, installer les packages nécessaires :

```r
install.packages(c("dplyr", "tidyr", "lubridate", "readr", "ggplot2", "mclust", "dbscan", "cluster", "sf", "scales", "vctrs", "arrow", "tibble"))
```

Vérifier la connexion internet, l'espace disque et les exclusions Git des gros fichiers TLC. Sous Windows, utiliser la bibliothèque personnelle R si la bibliothèque système est protégée.

## 3. Exécution reproductible

### Mode test (données simulées, non utilisables comme résultats scientifiques)

PowerShell :

```powershell
$env:NYC_TEST = "1"
Rscript tests/simuler_donnees.R
Rscript run_all.R
```

Linux/macOS :

```bash
NYC_TEST=1 Rscript tests/simuler_donnees.R
NYC_TEST=1 Rscript run_all.R
```

Résultats : `outputs_test/` et `figures_test/`. Les noms interprétés sur les données réelles ne doivent pas être appliqués aux clusters simulés ; remettre les noms à NULL dans une copie de configuration de test.

### Mode réel (janvier 2026, NYC TLC, taxis jaunes)

PowerShell :

```powershell
Remove-Item Env:NYC_TEST -ErrorAction SilentlyContinue
Rscript run_all.R
```

Linux/macOS :

```bash
unset NYC_TEST
Rscript run_all.R
```

Données : `data/`. Résultats : `outputs/` et `figures/`. Si nécessaire, récupérer les fichiers depuis la source officielle NYC TLC. Pour régénérer uniquement les figures à partir des résultats existants : `Rscript 09_visualisations.R`.

## 4. Résultats de référence observés

| Indicateur | Valeur |
|---|---:|
| Trajets initiaux | 3 724 889 |
| Trajets conservés | 3 508 506 (94,19 %) |
| Trajets exclus | 216 383 |
| Profils fiables (minimum 30 trajets) | 458 / 526 |
| Profils fiables de jour / nuit | 233 / 225 |
| Zones comparables jour et nuit | 224 |
| Clusters EM (covariance VVV) | 5 |
| Clusters DBSCAN hors bruit | 2 |
| Bruit DBSCAN | 14 / 458 (3,1 %) |
| Zones changeant de cluster EM | 98 / 224 (43,8 %) |
| MSS médian / troisième quartile / maximum | 1,13 / 1,88 / 3,59 |

Source : journal d'exécution réelle transmis le 1er décembre 2026. Ces valeurs correspondent à la configuration de référence ; elles devront être actualisées si celle-ci change.

## 5. Contrôles scientifiques

- [x] Exécution du pipeline sur les données simulées et réelles, d'après les journaux transmis.
- [x] Bilan de nettoyage : les exclusions successives concordent avec le total final.
- [x] Sélection de quatre variables : activité horaire (log1p), durée moyenne, taux de trajets longs et diversité des destinations. Distance moyenne écartée pour corrélation élevée (|r| = 0,98).
- [x] Interprétation descriptive des cinq groupes EM et des deux groupes DBSCAN.
- [x] Comparaison des silhouettes sur la même population non bruitée par DBSCAN (EM : 0,219 ; DBSCAN : 0,313).
- [x] Analyse des transitions : 126 zones inchangées et 98 changeantes, dont 73 transitions EM 5 vers EM 2.
- [ ] Vérifier l'absence de NA dans les variables des profils fiables et la normalisation à 372 heures par période.
- [ ] Confirmer les heures nominales de New York à la lecture du Parquet et après `force_tz` ; documenter le choix de représentation UTC sans décalage intentionnel.
- [ ] Vérifier la sélection EM : BIC de référence G=5 (-3043,053), mais une initialisation G=6 atteint -3034,198. Documenter la règle de sélection et sa sensibilité.
- [ ] Examiner la courbe k-distance et la sensibilité de DBSCAN (eps affiché 0,752, minPts=4). Le groupe dominant contient 441 profils, le second seulement 3.
- [ ] Réaliser et documenter au moins un test de sensibilité des seuils (par exemple MIN_TRAJETS = 20, 30, 50), en conservant les résultats de référence séparément. Ne pas réutiliser les noms de clusters sans vérifier leur correspondance.
- [ ] Vérifier visuellement les figures corrigées : légende ACP EM, axes de la matrice des transitions et sous-titres des quatre fiches individuelles.
- [ ] Vérifier les consignes académiques originales, finaliser le rapport et la soutenance.

## 6. Interprétation et limites

EM est retenu comme méthode de référence pour sa segmentation plus informative, non parce qu'il domine tous les indices. Sa silhouette globale est de 0,260 et son ARI moyen sur sous-échantillons de 0,726, contre 0,831 pour DBSCAN. Aucun échec de réajustement n'est signalé sur les 50 tirages réels pour les deux méthodes. La forte concentration de DBSCAN limite toutefois sa valeur typologique.

La validation externe par `service_zone` est descriptive et ne constitue pas une vérité terrain. Le MSS est une distance euclidienne entre profils standardisés, sans interprétation causale. Les contributions des variables sont des parts de la distance au carré. Les probabilités d'appartenance EM sont conditionnelles au modèle ajusté.

Les seuils de nettoyage (durée 1–180 min, distance maximale paramétrée à 100 miles, vitesse maximale paramétrée à 100 km/h), de fiabilité (30 trajets) et de trajet long (>10 km) sont des choix méthodologiques. Leur justification et leur sensibilité doivent être documentées. Les résultats portent exclusivement sur les trajets observés des taxis jaunes en janvier 2026, et non sur toute la mobilité de New York.

## 7. Pièces à conserver pour le rendu

- Scripts R, configuration, README et présent document.
- Journaux d'exécution test et réelle, versions de R et des packages (`sessionInfo()`).
- CSV de qualité, profils, variables retenues, BIC, grille DBSCAN, comparaison, transitions et MSS.
- Figures finales lisibles et résultats du test de sensibilité.
- Rapport et support de soutenance selon les consignes académiques.

Un dashboard Streamlit reste facultatif. Ne pas inclure les données volumineuses dans Git.
