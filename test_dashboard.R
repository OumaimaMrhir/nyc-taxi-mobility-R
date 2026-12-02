# Vérification à effectuer sur le poste R avant la soutenance.
# Exécution : Rscript test_dashboard.R (à la racine du dépôt).
stopifnot(dir.exists('dashboard'))
Sys.unsetenv(c('NYC_DASHBOARD_OUTPUTS','NYC_DASHBOARD_SENSITIVITY'))
setwd('dashboard')
parse(file='app.R')
source('app.R',local=TRUE)
stopifnot(nrow(p)==526,nrow(s)==458,nrow(z)==224,sum(z$change)==98)
stopifnot(q$n_avant[1]==3724889,tail(q$n_apres,1)==3508506,err_mss<0.00011)
stopifnot(nrow(geo)==263)
if(is.null(model)) stop(model_status)
# Vérifie une prédiction individuelle à partir des données observées.
r <- raw[1,,drop=FALSE]; prediction <- predict(model,newdata=transform_profiles(as.data.frame(r)))
stopifnot(length(prediction$classification)==1,abs(sum(prediction$z)-1)<1e-8)
stopifnot(prediction$classification==e$cluster_EM[match(r$id_profil,e$id_profil)])
# Test de la logique réactive (sans navigateur).
shiny::testServer(server, {
  session$setInputs(zone='201',method='EM',period='all',borough='all')
  stopifnot(nrow(filtered())==458,zz()$rang_MSS==1,abs(sum(cc()$contribution)-100)<1e-8)
  session$setInputs(period='jour')
  stopifnot(nrow(filtered())==233)
})
message('Contrôles R réussis. Vérifier également l’affichage dans le navigateur.')
