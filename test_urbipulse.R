# Exécuter depuis la racine du projet : Rscript test_urbipulse.R
options(warn=1)
stopifnot(file.exists('dashboard/app.R'))
required <- c('shiny','bslib','ggplot2','dplyr','tidyr','readr','leaflet','sf','DT','plotly','mclust')
missing <- required[!vapply(required,requireNamespace,logical(1),quietly=TRUE)]
if(length(missing)) stop('Packages manquants : ',paste(missing,collapse=', '))
invisible(parse(file='dashboard/app.R',encoding='UTF-8'))
cat('OK : syntaxe R\n')
local({
  prior <- Sys.getenv('NYC_DASHBOARD_OUTPUTS',unset=NA_character_)
  on.exit(if(is.na(prior)) Sys.unsetenv('NYC_DASHBOARD_OUTPUTS') else Sys.setenv(NYC_DASHBOARD_OUTPUTS=prior),add=TRUE)
  Sys.unsetenv('NYC_DASHBOARD_OUTPUTS')
  old <- setwd('dashboard'); on.exit(setwd(old),add=TRUE)
  env <- new.env(parent=globalenv())
  source('app.R',local=env,encoding='UTF-8')
  stopifnot(nrow(env$s)==458,nrow(env$z)==224,sum(env$z$change)==98,env$err_mss<0.00011)
  cat('OK : données de référence et MSS\n')
  if(is.null(env$model)) warning(env$model_status) else cat('OK : ',env$model_status,'\n')
  shiny::testServer(env$server,{
    session$setInputs(method='EM',period='all',borough='all',map_period='jour',zone=as.character(env$z$PULocationID[which.min(env$z$rang_MSS)]))
    for (name in c('home_total','home_clean','home_profiles','home_change','home_period','home_shift','quality_plot','coverage_plot','retention_plot','corr_plot','variance_plot','distribution_plot','loadings_plot','bic_plot','grid_plot','boot_plot','uncertainty_plot','borough_shift_plot','mss_dist_plot','sens_agree','sens_coverage','pca_plot','dna_plot','contrib_plot','gallery_ui')) {
      val <- output[[name]]
      if(is.null(val)) stop('Sortie vide : ',name)
      cat('OK : ',name,'\n',sep='')
    }
  })
})
cat('Contrôles terminés. Ouvrir le navigateur pour vérifier les cartes et les interactions.\n')
