# Guide pas a pas — VS Code / PowerShell — Janvier 2026

Cette version conserve les 9 scripts originaux, avec des correctifs ponctuels. Elle n'a pas ete executee ici : Rscript n'est pas disponible dans cet environnement. **Valider les sorties reelles avant de les utiliser dans le rapport.**

## Etape 0 — Sauvegarder l'ancien dossier

Ne pas ecraser le travail de votre collegue : extraire cette archive dans un nouveau dossier, puis comparer les modifications. Les sorties de 2025 ne sont pas reutilisables comme resultats 2026.

## Etape 1 — Ouvrir le dossier extrait dans VS Code

Dans le terminal PowerShell, depuis le nouveau dossier :

```powershell
Rscript --version
```

## Etape 2 — Installer les packages requis

```powershell
Rscript -e "install.packages(c('dplyr','lubridate','readr','vctrs','tidyr','ggplot2','scales','tibble','mclust','dbscan','cluster','sf','arrow'), repos='https://cloud.r-project.org')"
Rscript -e "sapply(c('dplyr','arrow','mclust','dbscan','sf'), requireNamespace, quietly=TRUE)"
```

Les valeurs doivent etre TRUE. En cas d'erreur, copier l'erreur exacte. R et les binaires CRAN doivent correspondre a votre version de R.

## Etape 3 — Test sans donnees reelles

```powershell
$env:NYC_TEST = '1'
Rscript tests/simuler_donnees.R
Rscript run_all.R
```

Verifier les dossiers `outputs_test/` et `figures_test/`. Les sorties de ce test **ne doivent jamais etre presentees comme des resultats NYC**.

## Etape 4 — Lancer sur les vraies donnees de janvier 2026

```powershell
Remove-Item Env:NYC_TEST -ErrorAction SilentlyContinue
Rscript run_all.R 2>&1 | Tee-Object -FilePath execution_2026.log
```

Le premier script telecharge :
- https://d37ci6vzurychx.cloudfront.net/trip-data/yellow_tripdata_2026-01.parquet
- https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv
- https://d37ci6vzurychx.cloudfront.net/misc/taxi_zones.zip

### Verification des resultats

1. `outputs/exploration_resume.csv` : nombre exact de trajets initiaux.
2. `outputs/journal_qualite.csv` : suppressions par regle, total final.
3. `outputs/zone_profiles.csv` : 2 lignes par zone, fiables seulement si >= 30 trajets.
4. `outputs/variables_retenues.csv` : variables, transformations et exclusions.
5. `outputs/EM_bic_par_G.csv` : BIC, choix du nombre de groupes.
6. `outputs/DBSCAN_grille.csv` : `eps`, `minPts`, silhouette, bruit.
7. `outputs/comparaison_EM_DBSCAN.csv` : comparaison scientifique.
8. `outputs/matrice_transitions.csv`, `outputs/mss_classement.csv` : changements jour/nuit.
9. `figures/` : graphiques et cartes.

## Etape 5 — Validation scientifique indispensable

- La TLC donne des heures locales : l'etiquette UTC dans le code sert uniquement a conserver les heures locales telles quelles, pas a changer de fuseau.
- Les doublons sont determines sur neuf colonnes seulement : deux courses distinctes peuvent sembler identiques. Mesurer l'impact et justifier la regle.
- Verifier les seuils duree 1–180 min, distance <100 miles et vitesse <100 km/h : ils peuvent ecarter des courses valides.
- La standardisation est globale sur les profils jour+nuit afin de comparer les labels d'un meme modele.
- Interpretez le BIC EM, les courbes k-distance de DBSCAN et le bruit ; ne pas retenir une methode sur la silhouette seule.
- Le score MSS mesure une difference descriptive, **pas** une anomalie certifiee ni une causalite.
- Les donnees Yellow Taxi representent les courses enregistrees, pas tous les deplacements ou la demande totale.

## Etape 6 — Rendus

Produire un rapport d'environ 10 pages, une soutenance de 15 minutes et 5 figures clefs : ACP EM, ACP DBSCAN, carte, comparaison des metriques, transition jour/nuit et MSS. Dashboard optionnel uniquement apres validation des resultats.

**Important :** ce depot reste organise pour un projet en binome dans le README d'origine ; ajuster les auteurs et le plan de travail si vous etes trois.
