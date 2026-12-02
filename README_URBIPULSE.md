# URBIPULSE — Urban Mobility Intelligence

**Every city has a pulse. We make it visible.**

Prototype académique — Master 2 IDEAL, Université de Lorraine. Chaima KACEM · Oumaima MRHIR · Yousra DOUMAS.

## Installation (Windows / PowerShell)

1. Arrêter le serveur Shiny en cours (`Ctrl+C`). Depuis la racine `nyc-taxi-mobility-R`, sauvegarder le dossier existant :
   ```powershell
   Copy-Item dashboard "$env:TEMP\dashboard_avant_urbipulse" -Recurse
   ```
2. Extraire cette archive dans la racine du projet. Remplacer les fichiers du dossier `dashboard/` quand Windows le demande. Conserver les scripts du pipeline 01–10 et le script `11_dashboard.R` existant.
3. Si nécessaire, installer les packages à l'aide du script existant : `Rscript install_dashboard.R`. Aucun nouveau package R n'est requis par cette mise à jour.
4. Tester : `Rscript test_urbipulse.R` (syntax check, données, MSS, sorties Shiny ; modèle EM vérifié au démarrage). Le test cible le snapshot fourni et n'exécute pas de nouveau clustering.
5. Lancer : `Rscript 11_dashboard.R` puis ouvrir `http://127.0.0.1:3838`. Si le lanceur n'existe pas, utiliser :
   ```powershell
   Rscript -e "shiny::runApp('dashboard', host='127.0.0.1', port=3838, launch.browser=TRUE)"
   ```

## Nouveautés

- Accueil produit, logo vectoriel, slogan, navigation et design responsive (bleu nuit, jaune taxi, turquoise).
- Data Trust : audit, couverture des profils et évolution de la conservation des courses.
- Exploration : corrélations, variance cumulée ACP, distributions des quatre variables retenues, coefficients des axes.
- PulseDiscovery : BIC, grille DBSCAN, stabilité par sous-échantillonnage et incertitude EM, en plus des cartes et graphiques existants.
- Mobility DNA / PulseShift : sélecteurs synchronisés, profils, contributions MSS, transitions, taux de changement par arrondissement et histogramme MSS selon la stabilité de classe, comparaison appariée jour/nuit.
- Simulateur : modèle EM original et transformations originales, avec désactivation si les prédictions de contrôle ne concordent pas.
- PulseTrust : concordance ARI entre seuils, couverture, stabilité et classement MSS.
- Galerie : 20 PNG originaux de `figures.zip`, conservés tels quels (dont k-distance, cartes et fiches individuelles). Masquée pour les runs externes pour éviter les mélanges de résultats.

## Données et limites

Tous les CSV, le GeoJSON et le RDS sont inchangés par rapport à `dashboard.zip`. Les nouveaux graphiques sont calculés à partir de ces fichiers agrégés ; aucune course fictive ni réestimation de modèle. Les PNG de la galerie proviennent de l'archive `figures.zip` précédemment fournie ; ils ne sont pas recalculés. Les cartes utilisent les géométries locales et un fond OpenStreetMap facultatif nécessitant une connexion. Le simulateur est descriptif, non causal et non prédictif de la demande future. Si un CSV complémentaire est absent d'un run externe, le graphique correspondant affiche un message explicite.

La syntaxe a fait l'objet d'un contrôle statique de délimiteurs et des identifiants UI/serveur ; les données ont fait l'objet de vérifications indépendantes. R/Shiny n'étant pas installé dans l'environnement de création, le test R et le rendu navigateur doivent être vérifiés localement.

## GitHub

Le dossier `dashboard/data/` contient seulement le snapshot agrégé et le modèle (pas les millions de courses brutes). Si ton `.gitignore` ignore `data/` ou `*.rds`, les fichiers peuvent être absents du dépôt. Après validation, depuis la branche personnelle :

```powershell
git add dashboard/app.R dashboard/www test_urbipulse.R README_URBIPULSE.md
git add -f dashboard/data
git diff --cached --stat
git commit -m "feat: rebrand dashboard as URBIPULSE and expand scientific visualizations"
git push
```

Vérifier `git remote -v` et `git branch --show-current` avant le push. Ne pas forcer l'ajout du dossier `data/` à la racine du projet.
