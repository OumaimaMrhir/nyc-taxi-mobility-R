# Lance tout le pipeline dans l'ordre. A executer depuis la racine du projet :
#   Rscript run_all.R            (donnees reelles)
#   NYC_TEST=1 Rscript tests/simuler_donnees.R && NYC_TEST=1 Rscript run_all.R   (donnees simulees)
scripts <- c("01_collecte.R", "02_nettoyage.R", "03_features.R", "04_exploration.R",
             "05_EM.R", "06_DBSCAN.R", "07_comparaison.R", "08_jour_nuit.R", "09_visualisations.R")
for (s in scripts) {
  message("\n################ ", s, " ################")
  source(s, local = new.env())
}
message("\nPipeline termine.")
