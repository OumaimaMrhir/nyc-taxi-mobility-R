# Exécuter depuis la racine du dépôt : Rscript install_dashboard.R
p <- c('shiny','bslib','ggplot2','dplyr','tidyr','readr','leaflet','sf','DT','plotly','mclust')
missing <- p[!vapply(p,requireNamespace,logical(1),quietly=TRUE)]
if(length(missing)) install.packages(missing,repos='https://cloud.r-project.org')
missing <- p[!vapply(p,requireNamespace,logical(1),quietly=TRUE)]
if(length(missing)) stop('Packages non installés : ',paste(missing,collapse=', '))
message('Installation terminée. Lancer Rscript 11_dashboard.R')
