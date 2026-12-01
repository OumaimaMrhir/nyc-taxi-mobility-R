# Analyse de sensibilite du seuil minimal de trajets (20, 30, 50).
# Executer depuis la racine du projet. Aucun changement de config.R ou outputs/.
local({
  racine <- normalizePath('.', winslash = '/', mustWork = TRUE)
  Sys.setenv(NYC_TEST = '0')
  scripts <- sprintf('%02d_%s.R', 4:8, c('exploration','EM','DBSCAN','comparaison','jour_nuit'))
  requis <- c('config.R','utils.R',scripts)
  stopifnot(all(file.exists(requis)))
  ref <- file.path(racine, 'outputs')
  lire <- function(d, f) readr::read_csv(file.path(d, f), show_col_types = FALSE)
  profils <- lire(ref, 'zone_profiles.csv')
  stopifnot(all(profils$fiable == (profils$n_trajets >= 30)))
  stopifnot(!anyDuplicated(profils[c('PULocationID','periode')]))
  # Un nouveau dossier par execution : aucune sortie precedente ecrasee.
  base <- tempfile('analyse_', tmpdir = file.path(racine, 'sensibilite'))
  dir.create(base, recursive = TRUE)
  dossiers <- setNames(character(3), c('20','30','50'))
  dossiers['30'] <- file.path(base, 'seuil_30', 'outputs')
  dir.create(dossiers['30'], recursive = TRUE)
  fichiers_ref <- c('zone_profiles.csv','clusters_EM.csv','clusters_DBSCAN.csv',
                    'zones_jour_nuit.csv','stabilite_bootstrap.csv','variables_retenues.csv')
  stopifnot(all(file.copy(file.path(ref, fichiers_ref), dossiers['30'])))
  file.copy(file.path(racine, 'config.R'), file.path(base, 'config_reference_30.R'))
  rscript <- file.path(R.home('bin'), if (.Platform$OS.type == 'windows') 'Rscript.exe' else 'Rscript')
  for (seuil in c(20L, 50L)) {
    scenario <- file.path(base, paste0('seuil_', seuil))
    dir.create(scenario); dir.create(file.path(scenario,'outputs')); dir.create(file.path(scenario,'figures'))
    stopifnot(all(file.copy(file.path(racine, requis), scenario)))
    cfg <- file.path(scenario,'config.R')
    # Les scripts rechargent config.R : les surcharges doivent etre dans la copie.
    data_path <- encodeString(file.path(racine,'data'), quote = '"')
    cat('\n# Surcharges propres au scenario\n',
        sprintf('MIN_TRAJETS <- %d\n', seuil),
        'NOMS_PROFILS_EM <- NULL\nNOMS_PROFILS_DBSCAN <- NULL\n',
        'METHODE_REFERENCE <- "EM"\n',
        sprintf('DATA_DIR <- %s\n', data_path),
        'F_LOOKUP <- file.path(DATA_DIR, "taxi_zone_lookup.csv")\n',
        'F_TRAJETS <- file.path(DATA_DIR, "yellow_tripdata_2026-01.parquet")\n',
        'F_SHAPE_ZIP <- file.path(DATA_DIR, "taxi_zones.zip")\n',
        'F_SHAPE_DIR <- file.path(DATA_DIR, "taxi_zones")\n',
        file = cfg, append = TRUE, sep = '')
    d <- profils
    d$statut <- ifelse(d$n_trajets == 0, 'absent', ifelse(d$n_trajets < seuil, 'peu_de_trajets','fiable'))
    d$fiable <- d$statut == 'fiable'
    out <- file.path(scenario,'outputs'); dossiers[as.character(seuil)] <- out
    readr::write_csv(d,file.path(out,'zone_profiles.csv'))
    readr::write_csv(d[!d$fiable,c('PULocationID','zone','borough','periode','n_trajets','statut')],file.path(out,'zones_non_fiables.csv'))
    # Processus R independant, avec repertoire de travail isole.
    ancien <- getwd()
    tryCatch({
      setwd(scenario)
      for (s in scripts) {
        message('\nSeuil ', seuil, ' : ', s)
        code <- system2(rscript, args = shQuote(s))
        if (code != 0L) stop('Echec du script ', s, ' au seuil ', seuil)
      }
    }, finally = setwd(ancien))
  }
  em <- lapply(dossiers, lire, f='clusters_EM.csv')
  db <- lapply(dossiers, lire, f='clusters_DBSCAN.csv')
  zj <- lapply(dossiers, lire, f='zones_jour_nuit.csv')
  ids <- Reduce(intersect, lapply(em, function(x) x$id_profil))
  ids <- Reduce(intersect, c(list(ids), lapply(db, function(x) x$id_profil)))
  zones <- Reduce(intersect, lapply(zj, function(x) x$PULocationID))
  ari <- function(a,b) if(length(a)>1) mclust::adjustedRandIndex(a,b) else NA_real_
  lignes <- lapply(names(dossiers), function(k) {
    d <- dossiers[[k]]; p <- lire(d,'zone_profiles.csv'); b <- lire(d,'stabilite_bootstrap.csv')
    e <- em[[k]]; g <- db[[k]]; j <- zj[[k]]
    e0 <- em[['30']]; g0 <- db[['30']]; j0 <- zj[['30']]
    je <- j[match(zones,j$PULocationID),]; jr <- j0[match(zones,j0$PULocationID),]
    data.frame(seuil=as.integer(k), profils_fiables=sum(p$fiable), zones_comparables=nrow(j),
      clusters_EM=length(unique(e$cluster_EM)), clusters_DBSCAN=length(setdiff(unique(g$cluster_DBSCAN),0)),
      bruit_pct=100*mean(g$bruit), stabilite_EM=mean(b$EM,na.rm=TRUE), stabilite_DBSCAN=mean(b$DBSCAN,na.rm=TRUE),
      echecs_EM=sum(!is.finite(b$EM)), echecs_DBSCAN=sum(!is.finite(b$DBSCAN)),
      changement_pct=100*mean(j$change), MSS_median=median(j$MSS), MSS_max=max(j$MSS),
      profils_communs=length(ids), zones_communes=length(zones),
      ARI_EM_vs_30=ari(e$cluster_EM[match(ids,e$id_profil)],e0$cluster_EM[match(ids,e0$id_profil)]),
      ARI_DBSCAN_vs_30_bruit_inclus=ari(g$cluster_DBSCAN[match(ids,g$id_profil)],g0$cluster_DBSCAN[match(ids,g0$id_profil)]),
      changement_pct_zones_communes=100*mean(je$change),
      correlation_rangs_MSS_vs_30=cor(je$MSS,jr$MSS,method='spearman'),
      variables=paste(subset(lire(d,'variables_retenues.csv'),statut=='retenue')$variable,collapse=';'))
  })
  bilan <- do.call(rbind,lignes)
  readr::write_csv(bilan,file.path(base,'comparaison_sensibilite.csv'))
  print(bilan, row.names=FALSE)
  message('\nResultats : ', base)
  message('Fichier a transmettre : comparaison_sensibilite.csv')
})
