# Exécuter depuis la racine du projet, en mode local uniquement.
if(!dir.exists('dashboard')) stop('Lancer ce script depuis la racine du projet.')
if(!requireNamespace('shiny',quietly=TRUE)) stop('Exécuter Rscript install_dashboard.R')
shiny::runApp('dashboard',host='127.0.0.1',port=3838,launch.browser=TRUE)
