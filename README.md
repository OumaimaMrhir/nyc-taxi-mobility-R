<div align="center">

# URBIPULSE — Urban Mobility Intelligence

### Every city has a pulse. We make it visible.

De 3,7 millions de courses à des signatures de mobilité explicables.

**Data Engineering · Fouille de données · Clustering · Analyse spatio-temporelle**

![R](https://img.shields.io/badge/R-%E2%89%A5%204.2-276DC3?logo=r&logoColor=white)
![Data](https://img.shields.io/badge/Source-NYC%20TLC-F5C518)
![Period](https://img.shields.io/badge/P%C3%A9riode-Janvier%202026-16324F)
![Models](https://img.shields.io/badge/Mod%C3%A8les-EM%20%7C%20DBSCAN-00897B)
![Scope](https://img.shields.io/badge/Projet-Master%202%20IDEAL-16324F)

**Université de Lorraine — Metz · Fouille de données avancée**

[Présentation](#1-contexte-et-problématique) · [Données](#2-description-et-pertinence-des-données) · [Pipeline](#3-architecture-du-pipeline) · [Résultats](#6-résultats-des-classifications) · [Robustesse](#8-analyse-de-sensibilité) · [Exécution](#9-installation-et-reproduction-complète-du-projet)

[**Découvrir le dashboard**](#urbipulse--le-prototype-interactif) · [Guide du dashboard](README_URBIPULSE.md)

<img src="docs/screenshots/urbipulse-dashboard.webp" alt="Capture réelle de la page d’accueil URBIPULSE : navigation, slogan et indicateurs de mobilité" width="1100">

*Capture réelle du prototype R Shiny exécuté localement — NYC TLC, janvier 2026.*

</div>

---

## URBIPULSE — Le prototype interactif

URBIPULSE transforme les résultats de fouille de données en un observatoire interactif de la mobilité urbaine. Le prototype s’appuie sur les résultats agrégés du pipeline R et le modèle EM entraîné, sans recharger les millions de courses à chaque ouverture.

| Pilier | Valeur apportée |
|---|---|
| **Data Trust** | Qualifier les données et rendre les exclusions traçables. |
| **Mobility DNA** | Explorer les signatures territoriales issues du clustering. |
| **PulseShift** | Mesurer les changements jour/nuit et décomposer le MSS. |
| **PulseView** | Rendre les résultats accessibles par une interface interactive. |

Le dashboard V2 propose neuf onglets : Accueil, Data Trust, Exploration, PulseDiscovery, Mobility DNA, PulseShift, Simulateur, PulseTrust et Galerie. Les usages décisionnels restent exploratoires : le prototype ne prédit pas la demande future et ne démontre pas de causalité.

### Lancer le dashboard localement

Depuis la racine du dépôt, après installation de R :

```powershell
Rscript install_dashboard.R
Rscript test_urbipulse.R
Rscript 11_dashboard.R
```

Ouvrir ensuite [http://127.0.0.1:3838](http://127.0.0.1:3838). Le snapshot agrégé fourni dans `dashboard/data/` doit être présent, y compris le modèle EM pour le simulateur. La capture ci-dessus confirme l’affichage de l’accueil ; les autres fonctionnalités doivent être testées localement. Voir le [guide technique](README_URBIPULSE.md).

## Résumé des résultats

| Indicateur | Résultat de référence |
|:---|---:|
| Courses brutes | **3 724 889** |
| Courses après nettoyage | **3 508 506** |
| Taux de conservation | **94,19 %** |
| Profils zone-période fiables | **458 / 526** |
| Couverture du volume nettoyé par ces profils | **99,984 %** |
| Zones comparables jour/nuit | **224** |
| Profils EM retenus | **5** |
| Zones changeant de cluster EM | **98 / 224 (43,75 %)** |
| Corrélation des classements MSS entre scénarios | **≈ 0,9987** |

Ces résultats concernent les taxis jaunes de janvier 2026 et la configuration de référence à 30 trajets minimum par profil. Ils ne décrivent pas l'ensemble des déplacements new-yorkais.

## 1. Contexte et problématique

La mobilité urbaine n'est homogène ni dans l'espace ni dans le temps. Une zone peut concentrer des courses courtes et fréquentes en journée, tandis qu'une autre présente une activité plus faible et des déplacements plus longs. L'étude de ces différences nécessite de dépasser le simple comptage des trajets pour construire des signatures multidimensionnelles comparables.

**Question de recherche : comment caractériser les profils de mobilité des zones de départ des taxis jaunes et quantifier leur évolution entre le jour et la nuit ?**

Le projet répond à cette question au moyen d'une chaîne analytique reproductible : constitution d'une base multisource, contrôle de qualité, agrégation des courses, classification non supervisée, évaluation comparative et mesure continue des changements temporels.

Trois contributions structurent le travail :

- **Ingénierie des données :** exploitation de données publiques réelles, intégration géographique, règles de nettoyage explicites et journalisation des exclusions.
- **Fouille de données :** comparaison d'un mélange gaussien estimé par EM et d'une classification par densité DBSCAN, sans réduire la qualité des méthodes à un seul indicateur.
- **Analyse spatio-temporelle :** construction d'un Mobility Shift Score (MSS), cartographie des changements et étude de sensibilité des résultats.

## 2. Description et pertinence des données

### 2.1 Sources et constitution de la base

Les données proviennent directement de la [New York City Taxi and Limousine Commission (NYC TLC)](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page), sans passer par Kaggle. Ce choix offre une source institutionnelle, une granularité transactionnelle et un référentiel spatial permettant d'étudier conjointement l'activité, la durée, la distance et la diversité des destinations.

| Ressource officielle | Format | Contenu et rôle |
|---|---|---|
| [Yellow Taxi — janvier 2026](https://d37ci6vzurychx.cloudfront.net/trip-data/yellow_tripdata_2026-01.parquet) | Parquet | 3 724 889 courses, 20 colonnes, 64,17 Mo (décimaux) |
| [Taxi Zone Lookup](https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv) | CSV | 265 identifiants, noms de zones, arrondissements et catégories de service |
| [Taxi Zones](https://d37ci6vzurychx.cloudfront.net/misc/taxi_zones.zip) | Shapefile / ZIP | Géométries des zones permettant les jointures spatiales et la cartographie |

L'unité d'observation initiale est une course enregistrée, et non une personne. La période étudiée est janvier 2026. Le fichier Parquet permet une lecture sélective des colonnes ; seules neuf sont chargées par le pipeline.

### 2.2 Dictionnaire des champs sélectionnés

| Colonne | Type logique | Description | Rôle |
|---|---|---|---|
| `VendorID` | Identifiant entier | Fournisseur des enregistrements | Contexte transactionnel |
| `tpep_pickup_datetime` | Horodatage | Début de la course | Période, jour/nuit, durée |
| `tpep_dropoff_datetime` | Horodatage | Fin de la course | Durée et cohérence temporelle |
| `passenger_count` | Entier nullable | Nombre de passagers déclaré | Audit des valeurs manquantes, hors clustering |
| `trip_distance` | Numérique | Distance en miles | Conversion en km, vitesse et trajets longs |
| `PULocationID` | Identifiant entier | Zone de départ | Clé principale du profil de mobilité |
| `DOLocationID` | Identifiant entier | Zone d'arrivée | Diversité des destinations et contrôle des zones |
| `fare_amount` | Numérique | Montant tarifaire en USD | Champ transactionnel conservé, hors clustering |
| `total_amount` | Numérique | Montant total enregistré en USD | Champ transactionnel conservé, hors clustering |

Les autres champs sources ne sont pas nécessaires à la problématique retenue. La segmentation ne repose pas sur les tarifs ni sur les caractéristiques individuelles des passagers. Les définitions complètes sont disponibles dans la [documentation officielle TLC](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page).

### 2.3 Intégration et granularité analytique

```mermaid
erDiagram
    TRIPS }o--|| ZONES : "PULocationID"
    TRIPS }o--|| ZONES : "DOLocationID"
    ZONES ||--o| GEOMETRIES : "LocationID"
    ZONES ||--o{ PROFILES : "zone x periode"
    TRIPS {
        datetime pickup
        datetime dropoff
        int PULocationID
        int DOLocationID
        float trip_distance
    }
    ZONES {
        int LocationID PK
        string Zone
        string Borough
        string service_zone
    }
    GEOMETRIES {
        int LocationID
        geometry polygon
    }
    PROFILES {
        string id_profil PK
        int PULocationID
        string periode
        int n_trajets
        boolean fiable
    }
```

*Schéma conceptuel des relations entre les fichiers et la table analytique, et non une base SQL implémentée.*

Les identifiants 264 et 265 sont exclus. La grille de référence comporte ainsi 263 identifiants × 2 périodes, soit 526 profils possibles. Elle inclut les zones absentes ou peu actives, ce qui évite de confondre absence de données et absence de mobilité. Le référentiel inclut également Newark Airport (EWR) : son périmètre n'est donc pas strictement limité aux cinq arrondissements administratifs.

### 2.4 Représentativité et valeur analytique

La base offre une couverture importante des courses de taxis jaunes, mais sa distribution spatiale est déséquilibrée : Manhattan représente environ 85,9 % des courses nettoyées. Les analyses par profil donnent une place à chaque couple zone-période fiable, plutôt que de pondérer implicitement chaque zone par son volume de courses.

La distinction entre **couverture territoriale** (458/526 profils, soit 87,1 %) et **couverture transactionnelle** (3 507 945/3 508 506 courses, soit 99,984 %) justifie le seuil de fiabilité. Celui-ci exclut 68 profils, dont certains sans course, mais seulement 561 courses nettoyées des profils utilisés pour le clustering.

## 3. Architecture du pipeline

```mermaid
flowchart TD
    A[Sources officielles NYC TLC] --> B[01 · Collecte et audit initial]
    B --> C[02 · Nettoyage et journal qualité]
    C --> D[03 · Profils zone × période]
    D --> E[04 · Exploration et standardisation]
    E --> F[05 · EM / mélange gaussien]
    E --> G[06 · DBSCAN / densité]
    F --> H[07 · Évaluation comparative]
    G --> H
    H --> I[08 · Transitions jour-nuit et MSS]
    I --> J[09 · Cartes et fiches de mobilité]
    D --> K[10 · Sensibilité : seuils 20 / 30 / 50]
    K --> L[Comparaison de robustesse]
    J --> M[Résultats et rapport]
    L --> M
    classDef source fill:#F5C518,color:#172B4D,stroke:#D4A900;
    classDef model fill:#DCEEFF,color:#16324F,stroke:#276DC3;
    classDef result fill:#D7F2EB,color:#075B50,stroke:#00897B;
    class A source;
    class F,G model;
    class J,L,M result;
```

Chaque étape possède des entrées et sorties explicites. `config.R` centralise les paramètres, `utils.R` mutualise les fonctions et `run_all.R` orchestre les étapes 01 à 09. L'analyse de sensibilité est indépendante afin de préserver les résultats de référence.

## 4. Prétraitement et qualité des données

L'audit initial révèle notamment 125 738 distances non positives, 45 070 incohérences temporelles et 1 088 058 valeurs manquantes dans `passenger_count`. Ce dernier champ n'intervient pas dans les variables de mobilité : ses valeurs manquantes ne justifient pas de supprimer les courses correspondantes.

### 4.1 Règles de nettoyage et traçabilité

| Règle appliquée successivement | Courses retirées |
|---|---:|
| Valeurs manquantes dans les champs utilisés | 0 |
| Départs hors janvier 2026 | 8 992 |
| Arrivée antérieure ou égale au départ | 44 975 |
| Durée hors intervalle 1–180 min | 40 354 |
| Distance non plausible (positive, maximum 100 miles) | 98 514 |
| Vitesse moyenne non plausible (maximum 100 km/h) | 563 |
| Zones invalides | 22 985 |
| Doublons selon la règle du script | 0 |
| **Total retiré** | **216 383** |

Les exclusions sont séquentielles : une course rejetée à une étape ne peut être comptée à nouveau. Les nombres du diagnostic brut ne sont donc pas directement additionnables. Le journal [`journal_qualite.csv`](outputs/journal_qualite.csv) conserve les effectifs avant et après filtrage.

### 4.2 Construction des variables

Les profils sont calculés séparément pour les départs de jour (06 h–17 h 59) et de nuit (18 h–05 h 59). Chaque période représente 372 heures sur le mois étudié.

| Variable | Définition |
|---|---|
| `trajets_par_heure` | Nombre de courses du profil / 372 heures |
| `distance_moyenne_km` | Distance moyenne après conversion miles → km |
| `duree_moyenne_min` | Durée moyenne entre départ et arrivée |
| `taux_trajets_longs` | Proportion de courses de plus de 10 km |
| `diversite_destinations` | Entropie de Shannon normalisée sur les 263 identifiants |

La diversité est définie par $H=-\sum_j p_j\log(p_j)/\log(263)$, où $p_j$ est la proportion de courses vers la destination $j$. Elle mesure la dispersion des destinations observées, mais reste sensible au volume de courses disponible.

## 5. Analyse exploratoire et préparation statistique

<table>
<tr><td width="50%"><img src="figures/04_correlations.png" alt="Corrélations de Spearman"></td><td width="50%"><img src="figures/04_acp_periode.png" alt="Projection ACP par période"></td></tr>
<tr><td><b>Corrélations de Spearman.</b> La distance moyenne et le taux de trajets longs présentent une corrélation absolue de 0,98 ; la distance moyenne est retirée pour limiter la redondance.</td><td><b>ACP.</b> Les deux premiers axes expliquent environ 86 % de la variance. La projection facilite la lecture, mais les classifications sont ajustées dans l'espace des quatre variables retenues.</td></tr>
</table>

L'activité horaire présente une asymétrie importante et fait l'objet d'une transformation `log1p`. Les quatre variables restantes sont standardisées sur la population commune de profils de jour et de nuit. Cette préparation limite l'effet des différences d'unités et rend les distances comparables.

## 6. Résultats des classifications

### 6.1 EM : une typologie interprétable

Le mélange gaussien est ajusté avec `mclust`. Les modèles de 2 à 6 composantes sont examinés à partir du BIC de référence, puis dix initialisations par nombre de composantes permettent d'évaluer la sensibilité de l'ajustement.

<img src="figures/05_EM_bic_stabilite.png" alt="BIC de référence et stabilité EM" width="780">

Le modèle de référence retient cinq composantes, avec une covariance VVV et un BIC de −3043,053. Certaines initialisations à six composantes atteignent cependant −3034,198 : le choix de cinq groupes ne garantit donc pas un optimum global.

| Groupe EM | Interprétation descriptive | Profils | Courses/h | Durée moyenne | Courses > 10 km |
|---|---|---:|---:|---:|---:|
| 1 | Forte activité, trajets longs | 23 | 29,91 | 26,8 min | 54,0 % |
| 2 | Très faible activité, trajets longs | 142 | 0,48 | 27,6 min | 47,8 % |
| 3 | Très forte activité, trajets courts | 80 | 90,17 | 14,4 min | 6,3 % |
| 4 | Activité intermédiaire, trajets modérés | 64 | 16,55 | 20,1 min | 25,1 % |
| 5 | Faible activité, durée élevée | 149 | 2,69 | 35,6 min | 46,6 % |

<img src="figures/09_acp_EM.png" alt="Projection ACP des cinq profils EM" width="750">

### 6.2 DBSCAN : structure de densité et profils atypiques

La grille de paramètres explore plusieurs valeurs d'epsilon et de minPts. La règle de sélection privilégie la silhouette parmi les configurations admissibles (2 à 10 groupes, au plus 20 % de bruit). La configuration retenue est `eps ≈ 0,752` et `minPts = 4`.

<table><tr><td width="50%"><img src="figures/06_DBSCAN_kdistance.png" alt="Distances aux voisins"></td><td width="50%"><img src="figures/09_acp_DBSCAN.png" alt="Projection ACP DBSCAN"></td></tr></table>

DBSCAN identifie deux groupes de 441 et 3 profils ainsi que 14 observations non affectées (3,06 %). Le groupe dominant contient 96,3 % de tous les profils. Le bruit représente des observations isolées selon la densité, et non nécessairement des données erronées.

### 6.3 Comparaison multicritère

| Indicateur | EM | DBSCAN |
|---|---:|---:|
| Silhouette, sur les mêmes 444 profils | 0,219 | 0,313 |
| Davies-Bouldin, même population (↓) | 1,606 | 0,663 |
| Calinski-Harabasz, même population (↑) | 218,182 | 9,058 |
| Stabilité ARI, 50 sous-échantillons de 80 % | 0,726 | 0,831 |
| Échecs de réajustement | 0/50 | 0/50 |

L'ARI entre les deux partitions sur les points regroupés par DBSCAN est de −0,002 : les méthodes identifient des structures différentes. EM est conservé comme référence pour son pouvoir descriptif, malgré sa séparation modérée. DBSCAN complète l'analyse par une lecture des densités et des profils atypiques.

## 7. Analyse jour/nuit et Mobility Shift Score

### 7.1 Transitions entre profils

<img src="figures/09_transitions.png" alt="Matrice de transitions jour nuit" width="850">

Parmi les 224 zones comparables, 98 changent de groupe (43,75 %). La transition dominante EM 5 → EM 2 concerne 73 zones. Les lignes de la matrice représentent les profils de jour, les colonnes ceux de nuit ; les cases diagonales désignent les zones conservant leur groupe.

| Médiane des caractéristiques des zones comparables | Jour | Nuit |
|---|---:|---:|
| Courses/h | 2,98 | 1,33 |
| Distance moyenne (km) | 10,04 | 8,82 |
| Durée moyenne (min) | 32,27 | 21,51 |
| Taux de trajets longs | 39,81 % | 32,95 % |
| Diversité des destinations | 0,782 | 0,736 |

Les tests appariés de Wilcoxon indiquent des différences statistiquement significatives pour les cinq variables (p < 0,001). Ces écarts ne suffisent pas à établir une relation causale avec la congestion ou les motifs de déplacement.

### 7.2 Un indicateur continu du changement

Le **Mobility Shift Score** mesure la distance euclidienne entre les vecteurs standardisés de jour et de nuit d'une même zone :

$$MSS_i=\sqrt{\sum_{k=1}^{4}(z_{i,k}^{\mathrm{nuit}}-z_{i,k}^{\mathrm{jour}})^2}$$

Contrairement au simple changement de cluster, cet indicateur détecte aussi des variations à l'intérieur d'un même groupe. La médiane observée est de 1,1254 et le maximum de 3,5914.

<table><tr><td width="50%"><img src="figures/09_carte_MSS.png" alt="Carte du score MSS"></td><td width="50%"><img src="figures/09_classement_MSS.png" alt="Classement des zones par MSS"></td></tr></table>

Le Bronx présente un taux de changement de groupe de 78,4 %, contre 9,2 % à Manhattan, parmi les zones comparables de chaque arrondissement. Ces écarts reflètent les profils des taxis jaunes observés, pas l'intégralité de la mobilité locale.

### 7.3 Fiches d'identité de mobilité

<table><tr><td width="50%"><img src="figures/09_fiche_zone_201.png" alt="Fiche Rockaway Park"></td><td width="50%"><img src="figures/09_fiche_zone_170.png" alt="Fiche Murray Hill"></td></tr><tr><td><b>Rockaway Park :</b> MSS de 3,59, transition EM 5 → EM 2. La durée et la diversité contribuent fortement au changement.</td><td><b>Murray Hill :</b> profil EM 3 conservé entre le jour et la nuit, illustrant une mobilité relativement stable.</td></tr></table>

## 8. Analyse de sensibilité

La fiabilité d'un profil dépend du seuil minimal de courses. Le script `10_sensibilite.R` compare les seuils 20, 30 et 50, en réutilisant les profils calculés et en réajustant les étapes 04 à 08 pour les scénarios alternatifs.

| Indicateur | 20 | **30 (réf.)** | 50 |
|---|---:|---:|---:|
| Profils fiables | 468 | **458** | 444 |
| Zones comparables | 231 | **224** | 216 |
| Groupes EM | 6 | **5** | 5 |
| Groupes DBSCAN | 2 | **2** | 2 |
| Bruit DBSCAN | 14,74 % | **3,06 %** | 14,64 % |
| ARI EM vs référence, profils communs | 0,789 | **1** | 0,848 |
| ARI DBSCAN vs référence, bruit inclus | 0,310 | **1** | 0,214 |
| Zones changeant de groupe EM | 48,05 % | **43,75 %** | 50,93 % |
| MSS médian | 1,1318 | **1,1254** | 1,1283 |
| Spearman des MSS vs référence, zones communes | 0,9987 | **1** | 0,9987 |

Les comparaisons de partitions portent sur 444 profils communs et celles des rangs MSS sur 216 zones communes. La typologie EM est plus concordante entre ces configurations que DBSCAN ; le classement MSS est particulièrement robuste aux seuils testés. Cette expérience ne prouve pas une robustesse à toutes les autres décisions méthodologiques.

## 9. Installation et reproduction complète du projet

> **Démarrage rapide :** cloner la branche contenant la version finale, installer R et ses packages, puis lancer `Rscript run_all.R`. Les trois sources officielles sont récupérées par `01_collecte.R` si elles sont absentes. Le script `10_sensibilite.R` s'exécute ensuite séparément.

### 9.1 Préparer l'environnement

Installer [Git](https://git-scm.com/downloads) et [R](https://cran.r-project.org/) (version 4.2 ou supérieure). VS Code ou RStudio est facultatif. Prévoir une connexion Internet, de l'espace disque pour les fichiers intermédiaires et suffisamment de mémoire pour traiter plusieurs millions de courses. Les commandes ci-dessous s'exécutent depuis un terminal, à la racine du dépôt.

Sous Windows, vérifier :

```powershell
git --version
Rscript --version
```

Si `Rscript` n'est pas reconnu, ajouter le dossier `bin` de l'installation R au PATH ou utiliser son chemin complet (à adapter à la version installée).

### 9.2 Récupérer le code source

```powershell
git clone -b feature/mobility-analysis https://github.com/kacemchayma/nyc-taxi-mobility-R.git
cd nyc-taxi-mobility-R
```

Si la version finale est encore sur la branche de développement (après publication de celle-ci) :

```powershell
git switch feature/mobility-analysis
```

Après fusion de la Pull Request, la branche `main` pourra être utilisée directement. Vérifier la branche avec `git branch --show-current` et la présence de `config.R`, `utils.R` et `run_all.R` avec `Get-ChildItem` (ou `ls` sous Linux/macOS).

### 9.3 Installer les dépendances R

Sous PowerShell, créer d'abord la bibliothèque utilisateur pour éviter les erreurs de permissions dans `Program Files` :

```powershell
Rscript -e "dir.create(Sys.getenv('R_LIBS_USER'), recursive=TRUE, showWarnings=FALSE)"
```

Installer uniquement les packages absents :

```powershell
Rscript -e "p <- c('dplyr','tidyr','lubridate','readr','ggplot2','mclust','dbscan','cluster','sf','scales','vctrs','arrow','tibble'); m <- setdiff(p, rownames(installed.packages())); if(length(m)) install.packages(m, lib=Sys.getenv('R_LIBS_USER'), repos='https://cloud.r-project.org')"
```

Vérifier que tous les packages peuvent être chargés :

```powershell
Rscript -e "p <- c('dplyr','tidyr','lubridate','readr','ggplot2','mclust','dbscan','cluster','sf','scales','vctrs','arrow','tibble'); ok <- vapply(p, requireNamespace, logical(1), quietly=TRUE); print(ok); stopifnot(all(ok))"
```

Tous les résultats doivent être `TRUE`. Sous Linux/macOS, les mêmes commandes R peuvent être utilisées ; selon le système, `sf` et `arrow` peuvent nécessiter des bibliothèques système supplémentaires. Consulter leurs documentations si l'installation échoue.

### 9.4 Acquisition des données officielles

Les données volumineuses ne sont pas distribuées dans Git. La collecte est automatisée dans `01_collecte.R` et les URL sont centralisées dans `config.R`. En mode réel, le script réutilise les fichiers présents et télécharge les fichiers manquants.

```powershell
$env:NYC_TEST = "0"
Rscript 01_collecte.R
```

Si le téléchargement automatique échoue, récupérer manuellement les mêmes fichiers officiels (sans passer par Kaggle) :

| Fichier à placer dans `data/` | Lien direct | Fonction |
|---|---|---|
| `yellow_tripdata_2026-01.parquet` | [Télécharger le Parquet](https://d37ci6vzurychx.cloudfront.net/trip-data/yellow_tripdata_2026-01.parquet) | Courses réelles de janvier 2026 |
| `taxi_zone_lookup.csv` | [Télécharger le CSV](https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv) | Référentiel des identifiants de zones |
| `taxi_zones.zip` | [Télécharger le ZIP](https://d37ci6vzurychx.cloudfront.net/misc/taxi_zones.zip) | Géométries pour les cartes |

Alternative manuelle entièrement en PowerShell :

```powershell
New-Item -ItemType Directory -Path data -Force
Invoke-WebRequest -Uri 'https://d37ci6vzurychx.cloudfront.net/trip-data/yellow_tripdata_2026-01.parquet' -OutFile 'data/yellow_tripdata_2026-01.parquet'
Invoke-WebRequest -Uri 'https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv' -OutFile 'data/taxi_zone_lookup.csv'
Invoke-WebRequest -Uri 'https://d37ci6vzurychx.cloudfront.net/misc/taxi_zones.zip' -OutFile 'data/taxi_zones.zip'
Rscript 01_collecte.R
```

Le script de collecte extrait également le shapefile dans `data/taxi_zones/`. Ne pas modifier les fichiers bruts. Vérifier la structure obtenue :

```text
data/
├── yellow_tripdata_2026-01.parquet
├── taxi_zone_lookup.csv
├── taxi_zones.zip
└── taxi_zones/                 # Shapefile et fichiers associés
```

L'audit initial génère `outputs/exploration_schema.csv` et `outputs/exploration_resume.csv`. Pour le fichier utilisé dans cette étude, il doit retrouver 3 724 889 courses. Une éventuelle révision de la source officielle peut modifier ce chiffre.

### 9.5 Tester le pipeline sans données réelles (facultatif)

```powershell
$env:NYC_TEST = "1"
Rscript tests/simuler_donnees.R
Rscript run_all.R
```

Les données fictives et leurs résultats sont isolés dans `data_test/`, `outputs_test/` et `figures_test/`. Le message `Pipeline termine.` confirme que les neuf étapes ont été parcourues. Les chiffres du mode test ne constituent pas des résultats scientifiques. Les noms de clusters définis pour les données réelles ne doivent pas être interprétés en mode test.

### 9.6 Exécuter l'analyse réelle de bout en bout

Dans le même terminal, désactiver impérativement le mode test :

```powershell
$env:NYC_TEST = "0"
Rscript run_all.R
```

Cette commande lance les étapes 01 à 09 dans l'ordre, y compris la collecte. Il est donc inutile d'exécuter manuellement chaque script si l'on souhaite simplement reproduire le projet complet.

Pour conserver un journal d'exécution sous Windows :

```powershell
Rscript run_all.R 2>&1 | Tee-Object -FilePath execution_reelle.log
$LASTEXITCODE
```

Un code de sortie `0` et le message `Pipeline termine.` indiquent une exécution réussie. Selon la version de PowerShell, les messages R envoyés sur stderr peuvent apparaître sous la forme `NativeCommandError` ; vérifier le code de sortie et les messages effectifs avant de conclure à un échec.

### 9.7 Comprendre les entrées et sorties de chaque étape

| Étape | Entrée principale | Traitement | Sortie principale |
|---|---|---|---|
| `01_collecte.R` | Sources TLC | Téléchargement, audit et schéma | `exploration_resume.csv`, `exploration_schema.csv` |
| `02_nettoyage.R` | Courses brutes | Contrôles qualité, conversions | `taxi_cleaned.parquet` (ou RDS), `journal_qualite.csv` |
| `03_features.R` | Courses nettoyées + référentiel | Agrégation zone × période | `zone_profiles.csv`, `zones_non_fiables.csv` |
| `04_exploration.R` | Profils fiables | Corrélations, transformations, standardisation, ACP | `zone_profiles_scaled.csv`, `variables_retenues.csv`, `pca_coords.csv` |
| `05_EM.R` | Profils standardisés | Mélange gaussien, BIC, initialisations | `clusters_EM.csv`, `profils_clusters_EM.csv`, `modele_EM.rds` |
| `06_DBSCAN.R` | Profils standardisés | Grille eps/minPts et bruit | `clusters_DBSCAN.csv`, `DBSCAN_grille.csv`, `modele_DBSCAN.rds` |
| `07_comparaison.R` | Partitions EM et DBSCAN | Indices internes, accord et stabilité | `comparaison_EM_DBSCAN.csv`, `stabilite_bootstrap.csv` |
| `08_jour_nuit.R` | Modèle de référence + profils | Transitions et MSS | `zones_jour_nuit.csv`, `matrice_transitions.csv`, `mss_classement.csv` |
| `09_visualisations.R` | Résultats précédents + shapefile | Cartes, ACP, fiches individuelles | Graphiques PNG dans `figures/` |
| `10_sensibilite.R` | Profils et résultats réels au seuil 30 | Scénarios isolés 20 et 50, comparaison avec 30 | `sensibilite/analyse_*/comparaison_sensibilite.csv` |

Les fichiers tabulaires des étapes 01 à 09 sont enregistrés dans `outputs/`. Les scripts peuvent être exécutés séparément si leurs entrées existent. Par exemple, pour régénérer uniquement les figures après un changement de présentation :

```powershell
$env:NYC_TEST = "0"
Rscript 09_visualisations.R
```

Après un changement d'un paramètre statistique, reprendre à partir de la première étape affectée et relancer les étapes qui en dépendent. Les noms de clusters dans `config.R` doivent être revus si les partitions changent.

### 9.8 Exécuter le test de sensibilité

Après l'exécution réelle complète au seuil de référence `MIN_TRAJETS <- 30` et avec EM comme méthode de référence :

```powershell
Rscript 10_sensibilite.R
```

Le script reprend la table `zone_profiles.csv`, réutilise les résultats de référence et réexécute les étapes 04 à 08 pour les seuils 20 et 50, dans des dossiers séparés. Il ne recommence pas le téléchargement ni le nettoyage des courses. Il ne modifie pas le `config.R` principal.

```powershell
Get-ChildItem sensibilite -Recurse -Filter comparaison_sensibilite.csv
```

Le tableau compare notamment les effectifs, la stabilité ARI, les changements jour/nuit et la corrélation des classements MSS sur une population commune.

### 9.9 Équivalent Linux / macOS (Bash)

Après clonage et installation des dépendances :

```bash
# Test facultatif
NYC_TEST=1 Rscript tests/simuler_donnees.R
NYC_TEST=1 Rscript run_all.R

# Analyse réelle et sensibilité
NYC_TEST=0 Rscript run_all.R
NYC_TEST=0 Rscript 10_sensibilite.R
```

### 9.10 Vérifier les résultats et résoudre les erreurs courantes

| Contrôle de référence | Résultat observé dans l'étude |
|---|---:|
| Courses brutes | 3 724 889 |
| Courses nettoyées | 3 508 506 |
| Profils fiables | 458 |
| Zones comparables jour/nuit | 224 |
| Clusters EM | 5 |
| Clusters DBSCAN | 2 |
| Zones changeant de cluster EM | 98 |

Ces chiffres sont des repères pour la configuration étudiée, non une garantie de reproduction bit à bit avec d'autres versions de R, des packages ou des données.

| Problème | Action |
|---|---|
| `Rscript` non reconnu | Vérifier le PATH ou utiliser le chemin complet de l'exécutable |
| Bibliothèque R non accessible en écriture | Créer la bibliothèque utilisateur (section 9.3), puis relancer l'installation |
| Package manquant | Reprendre l'installation et vérifier `requireNamespace()` |
| Téléchargement interrompu | Vérifier la connexion, retirer uniquement le fichier incomplet, puis relancer la collecte ou télécharger manuellement |
| Fichier CSV intermédiaire introuvable | Exécuter les étapes précédentes dans l'ordre, depuis la racine du projet |
| Résultats dans `outputs_test/` | Désactiver `NYC_TEST` et relancer l'analyse réelle |
| Cartes absentes | Vérifier le ZIP et les fichiers du shapefile, puis relancer 01 et 09 |

Pour documenter l'environnement de reproduction :

```powershell
Rscript -e "sessionInfo()"
```

### 9.11 Configuration de référence

| Paramètre | Valeur |
|---|---|
| `MIN_TRAJETS` | 30 |
| `SEUIL_LONG_KM` | 10 |
| `G_RANGE` | `2:6` |
| `G_EM` | `NULL` (sélection BIC de référence) |
| `DBSCAN_EPS`, `DBSCAN_MINPTS` | `NULL` (sélection automatique) |
| `N_INIT` | 10 |
| `B_BOOT`, `PROP_BOOT` | 50, 0,8 |
| `METHODE_REFERENCE` | `"EM"` |
| `SEED` | 2026 |

Les noms des clusters renseignés dans `config.R` correspondent à la partition réelle de référence. Pour une nouvelle partition ou le mode simulé, les réinterpréter ou les remettre à `NULL` afin d'éviter d'attribuer des noms inadaptés.

## 10. Organisation du dépôt et livrables

```text
nyc-taxi-mobility-R/
├── 01_collecte.R             # Acquisition et audit initial
├── 02_nettoyage.R            # Data quality
├── 03_features.R             # Construction des profils
├── 04_exploration.R          # Analyse exploratoire, ACP
├── 05_EM.R                   # Mélange gaussien
├── 06_DBSCAN.R               # Classification par densité
├── 07_comparaison.R          # Évaluation multicritère
├── 08_jour_nuit.R            # Transitions et MSS
├── 09_visualisations.R       # Cartes et fiches
├── 10_sensibilite.R          # Robustesse
├── 11_dashboard.R            # Lancement du prototype Shiny
├── install_dashboard.R       # Dépendances du dashboard
├── test_urbipulse.R          # Validation du snapshot
├── dashboard/               # Application, données agrégées et galerie
├── docs/screenshots/         # Capture réelle du dashboard
├── README_URBIPULSE.md       # Guide du dashboard
├── config.R                  # Paramètres centralisés
├── utils.R                   # Fonctions communes
├── run_all.R                 # Orchestration 01–09
├── tests/simuler_donnees.R    # Générateur de données fictives
├── data/                     # Généré localement, hors Git
├── outputs/                  # Résultats et tables intermédiaires
├── figures/                  # Visualisations
├── sensibilite/              # Scénarios isolés et synthèse CSV
├── DEMARRAGE_VSCODE.md
├── VALIDATION_AVANT_RENDU.md
└── README.md
```

| Résultat | Fichier |
|---|---|
| Audit des données | [`exploration_schema.csv`](outputs/exploration_schema.csv), [`journal_qualite.csv`](outputs/journal_qualite.csv) |
| Base analytique | [`zone_profiles.csv`](outputs/zone_profiles.csv), [`variables_retenues.csv`](outputs/variables_retenues.csv) |
| Modèles et interprétation | [`EM_bic_par_G.csv`](outputs/EM_bic_par_G.csv), [`profils_clusters_EM.csv`](outputs/profils_clusters_EM.csv), [`DBSCAN_grille.csv`](outputs/DBSCAN_grille.csv) |
| Comparaison | [`comparaison_EM_DBSCAN.csv`](outputs/comparaison_EM_DBSCAN.csv) |
| Analyse temporelle | [`matrice_transitions.csv`](outputs/matrice_transitions.csv), [`mss_classement.csv`](outputs/mss_classement.csv) |
| Robustesse | `sensibilite/analyse_*/comparaison_sensibilite.csv` |
| Rapport académique | Dossier `docs/` si le rapport final est ajouté au dépôt |

## 11. Discussion, limites et perspectives

- **Périmètre :** un mois de taxis jaunes ; les VTC, transports en commun, taxis verts et autres modes ne sont pas étudiés.
- **Temporalité :** le code conserve les heures nominales des données en les représentant en UTC. Ce choix ne signifie pas que les courses ont eu lieu en UTC ; l'interprétation dépend de la convention horaire de la source.
- **Qualité :** les seuils de nettoyage sont des choix méthodologiques ; le test réalisé porte sur le seuil de fiabilité des profils, et non sur tous les filtres.
- **Modèles :** EM reste sensible aux initialisations et DBSCAN à ses paramètres et à la densité. Les classes ne sont pas une vérité terrain.
- **Validation externe :** `service_zone` constitue un référentiel descriptif, non une annotation des comportements de mobilité.
- **Perspectives :** extension à plusieurs mois et saisons, comparaison avec d'autres modes, évaluation de méthodes adaptées aux densités variables et exploration interactive des profils.

## 12. Références et environnement technique

- [NYC TLC — Trip Record Data et dictionnaires des variables](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page).
- Scrucca et al. (2016). *mclust 5: Clustering, Classification and Density Estimation Using Gaussian Finite Mixture Models*. The R Journal, 8(1), 289–317.
- Ester et al. (1996). *A Density-Based Algorithm for Discovering Clusters in Large Spatial Databases with Noise*. KDD.
- Rousseeuw (1987). *Silhouettes: A Graphical Aid to the Interpretation and Validation of Cluster Analysis*. Journal of Computational and Applied Mathematics, 20, 53–65.
- [R](https://www.r-project.org/) · [mclust](https://cran.r-project.org/package=mclust) · [dbscan](https://cran.r-project.org/package=dbscan) · [arrow](https://cran.r-project.org/package=arrow) · [sf](https://cran.r-project.org/package=sf) · [ggplot2](https://cran.r-project.org/package=ggplot2).

---

<div align="center">

**URBIPULSE — Urban Mobility Intelligence**  
*Université de Lorraine — Master 2 IDEAL — Fouille de données avancée*

**Des données brutes aux connaissances territoriales : qualité, interprétabilité et reproductibilité.**

</div>
