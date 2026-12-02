# NYC Mobility Lab — Explainable Urban Mobility Intelligence

Extension interactive du projet académique NYC Taxi Mobility Intelligence (Master 2 IDEAL). Application R Shiny indépendante du pipeline de calcul, fondée sur les résultats agrégés réels de janvier 2026. Aucune valeur fictive n'est utilisée dans les vues de l'application.

## Installation (Windows / PowerShell)

1. Extraire cette archive, puis **copier son contenu** dans la racine du projet `nyc-taxi-mobility-R`, à côté des scripts `01_collecte.R` à `10_sensibilite.R`. Ne pas remplacer les dossiers `outputs/` ni `data/` du pipeline.
2. Ouvrir un terminal VS Code à cette racine et vérifier R :

```powershell
Rscript --version
Rscript install_dashboard.R
```

3. Exécuter les contrôles R locaux (recommandé) :

```powershell
Rscript test_dashboard.R
```

4. Lancer l'application :

```powershell
Rscript 11_dashboard.R
```

Le navigateur s'ouvre sur `http://127.0.0.1:3838`. Si nécessaire, ouvrir cette adresse manuellement. Arrêt : `Ctrl+C` dans le terminal. Si le port est occupé, changer `port=3838` dans `11_dashboard.R`. Depuis RStudio, on peut aussi exécuter `shiny::runApp('dashboard')` à la racine. Internet nécessaire pour installer les packages et afficher le fond de carte OpenStreetMap ; les polygones TLC et les résultats sont locaux.

Utiliser une version récente de R et de `bslib` (avec `page_navbar`, `layout_columns`, `nav_select`), `ggplot2` (>= 3.4), `dplyr` (>= 1.0). L'installation télécharge les packages manquants depuis CRAN. Sur Linux, `sf` peut nécessiter GDAL/GEOS/PROJ installés par le gestionnaire de paquets système.

## Deux modes explicites

**Mode de référence (par défaut).** `dashboard/data/` contient les CSV agrégés réels provenant de `outputs.zip`, le modèle EM original `modele_EM.rds`, le CSV de sensibilité et les géométries TLC converties en GeoJSON WGS84. Le snapshot ne contient ni le Parquet brut ni le Parquet nettoyé. On peut donc ouvrir l'application sans exécuter le pipeline. Les géométries ont été simplifiées à une tolérance de 25 pieds dans EPSG:2263 avant reprojection ; elles sont destinées à l'exploration visuelle, pas à la mesure précise de surfaces.

**Mode résultats recalculés.** Après avoir lancé le pipeline d'origine, indiquer explicitement le chemin absolu de son dossier `outputs/` :

```powershell
$env:NYC_DASHBOARD_OUTPUTS = (Resolve-Path .\outputs).Path
Rscript 11_dashboard.R
```

La synthèse de sensibilité du snapshot n'est pas réutilisée dans ce mode. Si vous avez recalculé le test de sensibilité, choisir le CSV du même run :

```powershell
Get-ChildItem sensibilite -Recurse -Filter comparaison_sensibilite.csv
# Adapter ce chemin au fichier réellement obtenu :
$env:NYC_DASHBOARD_SENSITIVITY = 'C:\chemin\vers\comparaison_sensibilite.csv'
Rscript 11_dashboard.R
```

Pour revenir au snapshot :

```powershell
Remove-Item Env:NYC_DASHBOARD_OUTPUTS -ErrorAction SilentlyContinue
Remove-Item Env:NYC_DASHBOARD_SENSITIVITY -ErrorAction SilentlyContinue
Rscript 11_dashboard.R
```

Le fond géographique reste celui du référentiel TLC fourni avec l'application. Le mode recalculé est prévu pour le même référentiel et les quatre variables du projet, et non pour un autre système de zones. Si le modèle RDS n'est pas présent, si l'ordre des variables diffère ou si les prédictions de contrôle ne reproduisent pas les résultats, le simulateur est désactivé avec un diagnostic. Les autres onglets restent accessibles si leurs résultats sont cohérents.

## Fonctionnalités

| Onglet | Fonctionnalités | Fichiers principaux |
|---|---|---|
| Observatoire | KPI calculés, journal des exclusions, couverture par borough, valeurs manquantes | journal_qualite.csv, zone_profiles.csv, exploration_schema.csv |
| Clusters | ACP interactive, filtres, cartes EM/DBSCAN, effectifs et métriques | clusters_EM.csv, clusters_DBSCAN.csv, pca_coords.csv, profils_clusters_*.csv, comparaison_EM_DBSCAN.csv |
| Mobility DNA | Profils jour/nuit standardisés, variables dans leurs unités initiales, probabilités EM et export | zone_profiles.csv, zone_profiles_scaled.csv, clusters_EM.csv, zones_jour_nuit.csv |
| Shift Explainer | Carte MSS, top 15, contribution exacte des quatre variables, matrice des transitions, classement exportable | zones_jour_nuit.csv, zone_profiles_scaled.csv, matrice_transitions.csv |
| Simulateur EM | Modifier un profil hypothétique, classification et probabilités avec le modèle réel | modele_EM.rds, variables_retenues.csv |
| Robustesse | ARI moyen, corrélation des rangs MSS et synthèse des seuils 20/30/50 | comparaison_sensibilite.csv |

Le clic sur une zone comparable de la carte des clusters ouvre sa fiche Mobility DNA. Le clic sur la carte MSS sélectionne la zone utilisée pour l'explication. Une zone non comparable ne reçoit pas de MSS imputé.

### Explicabilité et simulation

Pour chaque zone comparable, la contribution d'une variable `j` est `100 * (z_nuit[j] - z_jour[j])^2 / MSS^2`. Si MSS vaut zéro, les contributions sont définies à zéro. Il s'agit d'une décomposition de la distance, et non d'une preuve causale. Le signe de l'écart est également disponible dans l'export et dans l'infobulle. Le simulateur applique les transformations de `variables_retenues.csv` (dont `log1p` pour l'intensité), les moyennes et écarts-types enregistrés, puis `predict.Mclust`. Il ne réentraîne pas le modèle. Les curseurs sont limités aux plages marginales observées ; leur combinaison peut néanmoins être atypique. Les probabilités sont conditionnelles au modèle de mélange et ne mesurent pas une fiabilité prédictive validée sur des données nouvelles.

## Contrôles de référence

- 3 724 889 courses initiales ; 3 508 506 conservées.
- 526 profils possibles ; 458 fiables ; 224 zones comparables ; 98 transitions de classe.
- 5 classes EM ; 2 groupes DBSCAN et 14 profils bruit.
- 263 géométries TLC ; les géométries non classées ou non comparables sont grises.
- Reconstruction de la standardisation et du MSS vérifiée indépendamment sur les CSV fournis (voir `VALIDATION_DASHBOARD.txt`).
- L'exécution R/Shiny et la validation du modèle sérialisé sont à effectuer localement avec `test_dashboard.R` : l'environnement de création de cette archive ne disposait pas de R. Aucun test de rendu navigateur n'a été exécuté dans cet environnement.

## Publication sur GitHub (sur votre branche personnelle)

```powershell
git branch --show-current
git remote -v
git add dashboard/ 11_dashboard.R install_dashboard.R test_dashboard.R README_DASHBOARD.md VALIDATION_DASHBOARD.txt
# Si *.rds est ignoré : ajouter uniquement ce petit modèle agrégé (environ 58 Ko).
git add -f dashboard/data/modele_EM.rds
git diff --cached --stat
git commit -m "feat: add interactive mobility observatory, explainable MSS and EM simulator"
git push -u origin feature/mobility-analysis
```

Vérifier que `origin` pointe vers le dépôt personnel voulu et que la branche active est bien `feature/mobility-analysis` avant le push. Ne pas utiliser `git push --force`. GitHub affiche le code et la documentation ; il n'héberge pas automatiquement un processus Shiny. Pour une démonstration publique en ligne, il faudrait un hébergement Shiny distinct.

## Sources et références

- NYC Taxi & Limousine Commission, [Trip Record Data](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page).
- [Documentation bslib](https://rstudio.github.io/bslib/reference/page_navbar.html).
- [Documentation predict.Mclust](https://mclust-org.github.io/mclust/reference/predict.Mclust.html).
- Modèles et fichiers agrégés : résultats expérimentaux du projet, janvier 2026.
