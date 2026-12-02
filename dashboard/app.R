# URBIPULSE — Urban Mobility Intelligence | résultats réels, janvier 2026
# Démarrage : shiny::runApp('dashboard') depuis la racine du projet.
packages <- c('shiny','bslib','ggplot2','dplyr','tidyr','readr','leaflet','sf','DT','plotly','mclust')
missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly=TRUE)]
if(length(missing)) stop('Packages manquants : ', paste(missing, collapse=', '), '. Lancer install_dashboard.R.')
suppressPackageStartupMessages({library(shiny); library(bslib); library(ggplot2); library(dplyr); library(tidyr); library(readr); library(leaflet); library(sf); library(DT); library(plotly)})
# Shiny fixe le dossier de travail à celui de app.R. Snapshot par défaut : cohérence et portabilité.
source_dir <- Sys.getenv('NYC_DASHBOARD_OUTPUTS', 'data')
if(!dir.exists(source_dir)) stop('Dossier de résultats introuvable : ',source_dir)
source_dir <- normalizePath(source_dir, winslash='/')
reference <- identical(source_dir, normalizePath('data', winslash='/'))
load_csv <- function(n) {
  f <- file.path(source_dir,paste0(n,'.csv'))
  if(!file.exists(f)) stop('Résultat manquant : ',f)
  read_csv(f, show_col_types=FALSE, progress=FALSE)
}
p <- load_csv('zone_profiles'); s <- load_csv('zone_profiles_scaled'); e <- load_csv('clusters_EM'); d <- load_csv('clusters_DBSCAN'); z <- load_csv('zones_jour_nuit'); q <- load_csv('journal_qualite'); v <- filter(load_csv('variables_retenues'),statut=='retenue'); pc <- load_csv('pca_coords'); pv <- load_csv('pca_variance'); cmp <- load_csv('comparaison_EM_DBSCAN'); tr <- load_csv('matrice_transitions'); schema <- load_csv('exploration_schema'); emprof <- load_csv('profils_clusters_EM'); dbprof <- load_csv('profils_clusters_DBSCAN')
# Les compléments scientifiques sont facultatifs pour les runs externes.
optional_csv <- function(n) {
  path <- file.path(source_dir,paste0(n,'.csv'))
  if(!file.exists(path)) return(NULL)
  tryCatch(read_csv(path,show_col_types=FALSE,progress=FALSE),error=function(err) NULL)
}
corr <- optional_csv('correlations'); bic <- optional_csv('EM_bic_par_G')
dbgrid <- optional_csv('DBSCAN_grille'); boot <- optional_csv('stabilite_bootstrap')
borough_shift <- optional_csv('changements_par_arrondissement'); paired <- optional_csv('ecarts_jour_nuit')
loads <- optional_csv('pca_loadings')
vars <- v$variable
labels <- c(trajets_par_heure='Courses / heure',duree_moyenne_min='Durée moyenne (min)',taux_trajets_longs='Trajets longs (%)',diversite_destinations='Diversité des destinations (0–1)')
stopifnot(length(vars)==4, setequal(vars,names(labels)), !anyDuplicated(s$id_profil), !anyDuplicated(e$id_profil), !anyDuplicated(d$id_profil), !anyDuplicated(z$PULocationID), !anyDuplicated(p[c('PULocationID','periode')]), setequal(s$id_profil,e$id_profil),setequal(s$id_profil,d$id_profil))
raw <- p |> filter(fiable) |> mutate(id_profil=paste(PULocationID,periode,sep='_'))
stopifnot(setequal(raw$id_profil,s$id_profil),setequal(pc$id_profil,s$id_profil), all(z$PULocationID %in% raw$PULocationID))
prof <- raw |> left_join(select(e,id_profil,cluster_EM,prob_max),by='id_profil') |> left_join(select(d,id_profil,cluster_DBSCAN,bruit),by='id_profil') |> left_join(pc,by='id_profil')
geo <- st_read('data/zones.geojson',quiet=TRUE) |> st_transform(4326)
stopifnot(!anyDuplicated(geo$LocationID))
# La géométrie est le référentiel TLC fourni, simplifié pour la navigation.
lookup <- distinct(p,PULocationID,zone,borough)
geo <- left_join(geo,lookup,by=c('LocationID'='PULocationID'))
# Sensibilité : jamais mélanger un nouveau run avec la synthèse de référence.
senspath <- if(reference) file.path(source_dir,'comparaison_sensibilite.csv') else Sys.getenv('NYC_DASHBOARD_SENSITIVITY','')
sens <- if(nzchar(senspath)&&file.exists(senspath)) read_csv(senspath,show_col_types=FALSE) else NULL
fmt <- function(x, digits=0) formatC(x,format='f',digits=digits,big.mark=' ',decimal.mark=',')
percent <- function(x) paste0(fmt(x,1),' %')
colors <- c('#E5AF19','#1D9A91','#4776C5','#DA7353','#8464BD','#5BA353','#B65D92','#718096')
cluster_pal <- function(x) { k <- sort(unique(x[!is.na(x)])); setNames(ifelse(k==0,'#64748b',colors[(k-1)%%length(colors)+1]),as.character(k)) }
# Contrôle de reconstruction des transformations et de l'ordre des variables.
transform_profiles <- function(df) {
  m <- as.matrix(df[,vars,drop=FALSE]); storage.mode(m)<-'double'
  for(j in seq_along(vars)) {
    if(v$transformation[j]=='log1p') m[,j] <- log1p(m[,j]) else if(v$transformation[j]!='aucune') stop('Transformation inconnue : ',v$transformation[j])
  }
  if(any(!is.finite(v$ecart_type_apres_transfo)|v$ecart_type_apres_transfo<=0)) stop('Échelle invalide')
  m <- sweep(sweep(m,2,v$moyenne_apres_transfo,'-'),2,v$ecart_type_apres_transfo,'/')
  colnames(m)<-vars; m
}
model <- NULL; model_status <- 'Modèle EM absent : exécuter 05_EM.R ou utiliser le snapshot.'
model_file <- file.path(source_dir,'modele_EM.rds')
if(file.exists(model_file)) {
  check <- tryCatch({
    fit <- readRDS(model_file)
    if(!inherits(fit,'Mclust')) stop('Le RDS ne contient pas un objet Mclust direct.')
    raw_order <- raw[match(s$id_profil,raw$id_profil),]
    x <- transform_profiles(as.data.frame(raw_order)); xref <- as.matrix(s[,vars])
    if(max(abs(x-xref))>1e-7) stop('Standardisation incohérente avec les profils enregistrés.')
    if(!is.null(colnames(fit$data))&&!identical(colnames(fit$data),vars)) stop('Ordre des variables du modèle différent.')
    if(!is.null(fit$data) && (!identical(dim(fit$data),dim(xref)) || max(abs(as.matrix(fit$data)-xref))>1e-7)) stop('Données d’entraînement différentes du snapshot.')
    pred_fit <- predict(fit,newdata=x)
    pred <- pred_fit$classification
    target <- e$cluster_EM[match(s$id_profil,e$id_profil)]
    if(length(pred)!=length(target)||anyNA(pred)||any(pred!=target)) stop('Les classes prédites ne reproduisent pas les classes enregistrées.')
    prob_cols <- paste0('prob_',seq_len(fit$G))
    prob_ref <- as.matrix(e[match(s$id_profil,e$id_profil),prob_cols,drop=FALSE])
    if(!identical(dim(pred_fit$z),dim(prob_ref)) || max(abs(pred_fit$z-prob_ref))>0.00011) stop('Probabilités différentes des résultats enregistrés.')
    fit
  },error=function(err) err)
  if(inherits(check,'error')) model_status <- paste('Simulateur désactivé :',conditionMessage(check)) else {model <- check; model_status <- paste('Modèle',model$modelName,'—',model$G,'classes ; prédictions vérifiées sur',nrow(s),'profils.')}
}
# MSS : contrôler le calcul sur l’ensemble des zones et signaler tout écart.
contrib <- function(id) {
  a <- s[s$PULocationID==id&s$periode=='jour',vars,drop=FALSE]; b <- s[s$PULocationID==id&s$periode=='nuit',vars,drop=FALSE]
  if(nrow(a)!=1||nrow(b)!=1) stop('Deux profils fiables requis.')
  j <- as.numeric(unlist(a)); n <- as.numeric(unlist(b)); sq <- (n-j)^2
  data.frame(variable=vars,libelle=unname(labels[vars]),jour=j,nuit=n,delta=n-j,carre=sq,contribution=if(sum(sq)>0)100*sq/sum(sq) else rep(0,length(sq)))
}
err_mss <- max(abs(vapply(z$PULocationID,function(id) sqrt(sum(contrib(id)$carre)),numeric(1))-z$MSS))
if(err_mss>0.00011) stop('Scores MSS incompatibles avec les profils standardisés.')
base_theme <- theme_minimal(base_size=13,base_family='sans')+theme(plot.title=element_text(face='bold',color='#101E30'),axis.title=element_text(color='#42566A',size=10),axis.text=element_text(color='#42566A'),panel.grid.major=element_line(color='#E8EDF2',linewidth=.35),panel.grid.minor=element_blank(),legend.position='bottom',plot.background=element_rect(fill='white',colour=NA),plot.margin=margin(10,12,10,12))
metric <- function(label,value,detail='') div(class='metric',div(class='metric-label',label),div(class='metric-value',value),div(class='metric-detail',detail))
plotcard <- function(title,id,height='330px') card(card_header(title),plotlyOutput(id,height=height),full_screen=TRUE)
zone_choices <- setNames(as.character(z$PULocationID),paste0(z$zone,' · ',z$borough,' [',z$PULocationID,']'))
zone_choices <- zone_choices[order(names(zone_choices))]
# L’identité produit est indépendante des données du run.
brand <- div(class='brand',tags$img(src='urbipulse-mark.svg',alt='',class='brand-mark'),div(span(class='brand-name','URBIPULSE'),span(class='brand-sub','URBAN MOBILITY INTELLIGENCE')))
section_intro <- function(k,title,description) div(class='section-intro',div(class='section-kicker',k),h2(title),p(description))
figure_names <- c('04_acp_periode.png'='ACP par période','04_correlations.png'='Corrélations de Spearman','04_distributions.png'='Distributions des indicateurs','05_EM_bic_stabilite.png'='EM : BIC et initialisations','05_EM_profils.png'='Profils EM','06_DBSCAN_grille.png'='Grille DBSCAN','06_DBSCAN_kdistance.png'='Distance au k-ième voisin','06_DBSCAN_profils.png'='Profils DBSCAN','07_stabilite.png'='Stabilité par sous-échantillonnage','09_acp_DBSCAN.png'='ACP DBSCAN','09_acp_EM.png'='ACP EM','09_carte_DBSCAN.png'='Carte DBSCAN','09_carte_EM.png'='Carte EM','09_carte_MSS.png'='Carte MSS','09_classement_MSS.png'='Classement MSS','09_fiche_zone_003.png'='Fiche zone 003','09_fiche_zone_022.png'='Fiche zone 022','09_fiche_zone_170.png'='Fiche zone 170','09_fiche_zone_201.png'='Fiche zone 201','09_transitions.png'='Transitions jour / nuit')
ui <- page_navbar(title=brand,id='tab',window_title='URBIPULSE | Urban Mobility Intelligence',fillable=FALSE,theme=bs_theme(version=5,bg='#F1F4F8',fg='#101E30',primary='#087E7C',base_font='Arial'),header=tagList(tags$link(rel='stylesheet',href='style.css'),div(class='top-status',span(class='status-dot'),span(if(reference) 'NYC TLC · JANVIER 2026 · SNAPSHOT DE RÉFÉRENCE' else 'RÉSULTATS LOCAUX · RUN PERSONNALISÉ'),span(class='top-status-right','MASTER 2 IDEAL · UNIVERSITÉ DE LORRAINE'))),
nav_panel('Accueil',value='home',
  div(class='hero',div(class='hero-content',div(class='eyebrow','URBAN INTELLIGENCE / NYC CASE STUDY'),h1('Every city has a pulse.',tags$br(),span('We make it visible.')),p('Des millions de courses aux signatures de mobilité. Découvrez, comparez et expliquez les rythmes de New York.'),div(class='hero-actions',actionButton('go_quality','Explorer les données',class='btn-primary'),actionButton('go_shift','Découvrir PulseShift',class='btn-outline-light'))),tags$img(src='city-pulse.svg',class='hero-art',alt='Illustration stylisée d’une ville et de son rythme')),
  div(class='metric-grid',uiOutput('home_total'),uiOutput('home_clean'),uiOutput('home_profiles'),uiOutput('home_change')),
  section_intro('01 / NOTRE SOLUTION','Quatre piliers. Une seule vision.','Un prototype d’intelligence urbaine fondé sur la fouille de données.'),
  div(class='pillars',lapply(list(c('01','Data Trust','Fiabiliser les données','go_trust'),c('02','Mobility DNA','Comprendre les signatures','go_dna'),c('03','PulseShift','Mesurer et expliquer','go_mss'),c('04','PulseView','Explorer les résultats','go_view')),function(a) div(class='pillar',span(class='pillar-no',a[1]),h3(a[2]),p(a[3]),actionButton(a[4],'Explorer →',class='btn-link')))),
  layout_columns(plotcard('Les rythmes de la ville · courses observées','home_period','300px'),plotcard('Transformation des zones · jour / nuit','home_shift','300px'),col_widths=c(6,6)),
  div(class='insight',strong('Périmètre scientifique : '),'courses de taxis jaunes enregistrées, et non l’ensemble de la mobilité urbaine. Le prototype est exploratoire et ne démontre pas de causalité.')),
nav_panel('Data Trust',value='quality',
  section_intro('01 / DATA TRUST','La confiance commence par les données','Auditer, documenter et qualifier les courses avant toute modélisation.'),
  div(class='metric-grid',uiOutput('kpi_total'),uiOutput('kpi_clean'),uiOutput('kpi_profiles'),uiOutput('kpi_change')),
  layout_columns(plotcard('Contrôles de qualité · exclusions séquentielles','quality_plot'),plotcard('Répartition géographique · courses conservées','borough_plot'),col_widths=c(7,5)),
  layout_columns(plotcard('Couverture des profils · statut de fiabilité','coverage_plot'),plotcard('Courses retenues après chaque filtre','retention_plot'),col_widths=c(6,6)),
  card(card_header('Journal d’audit'),DTOutput('quality_table')),card(card_header('Schéma des neuf champs lus par le pipeline'),DTOutput('schema_table'))),
nav_panel('Exploration',value='explore',
  section_intro('02 / FEATURE ENGINEERING','Construire une représentation pertinente','Visualiser les variables candidates, leur redondance et la variance expliquée par l’ACP.'),
  layout_columns(plotcard('Corrélations de Spearman · avant sélection','corr_plot','400px'),plotcard('ACP · variance expliquée','variance_plot','400px'),col_widths=c(7,5)),
  layout_columns(plotcard('Distributions jour / nuit · profils fiables','distribution_plot','500px'),plotcard('Contributions directionnelles · axes ACP (loadings)','loadings_plot','500px'),col_widths=c(7,5))),
nav_panel('PulseDiscovery',value='clusters',
  section_intro('03 / PULSE DISCOVERY','Les signatures cachées de la ville','Comparer la typologie probabiliste EM à la structure de densité DBSCAN.'),
  layout_columns(card(card_header('Filtres'),selectInput('method','Méthode',c('EM','DBSCAN')),radioButtons('period','Période',c('Toutes'='all','Jour'='jour','Nuit'='nuit'),inline=TRUE),selectInput('borough','Arrondissement',c('Tous'='all',sort(unique(prof$borough)))),helpText('Carte : choisir jour ou nuit ; gris = non classé, bruit DBSCAN = groupe 0.'),radioButtons('map_period','Période de la carte',c('Jour'='jour','Nuit'='nuit'),inline=TRUE)),plotcard('Projection ACP · profils fiables','pca_plot','400px'),col_widths=c(3,9)),
  layout_columns(card(card_header('Carte des zones TLC · cliquer pour ouvrir la fiche'),leafletOutput('cluster_map',height='490px')),plotcard('Effectifs par groupe · filtres actifs','count_plot','490px'),col_widths=c(7,5)),
  card(card_header('Caractéristiques des groupes (ensemble de référence)'),DTOutput('cluster_table')),card(card_header('Évaluation comparative EM / DBSCAN'),DTOutput('compare_table')),
  layout_columns(plotcard('EM · BIC de référence et meilleur BIC alternatif','bic_plot'),plotcard('DBSCAN · grille epsilon / minPts : bruit (%)','grid_plot'),col_widths=c(6,6)),
  layout_columns(plotcard('Stabilité des partitions · 50 sous-échantillons (référence)','boot_plot'),plotcard('EM · incertitude d’appartenance','uncertainty_plot'),col_widths=c(6,6))),
nav_panel('Mobility DNA',value='dna',
  section_intro('04 / MOBILITY DNA','Chaque quartier a sa signature','Comparer les caractéristiques observées de jour et de nuit.'),
  card(card_header('Sélectionner une zone comparable'),selectizeInput('zone','Zone',choices=zone_choices,selected=as.character(z$PULocationID[which.min(z$rang_MSS)]))),
  uiOutput('zone_metrics'),layout_columns(plotcard('Empreinte de mobilité · valeurs standardisées','dna_plot','350px'),card(card_header('Profil observé · unités originales'),DTOutput('dna_table'),uiOutput('dna_clusters')),col_widths=c(6,6)),
  card(card_header('Probabilités d’appartenance EM · jour / nuit'),plotlyOutput('prob_plot',height='270px')),
  downloadButton('download_zone','Exporter la fiche CSV')),
nav_panel('PulseShift',value='shift',
  section_intro('05 / PULSE SHIFT','Mesurer et expliquer les transformations','Le MSS complète les changements de classe par une distance continue entre profils.'),
  card(card_header('Zone à explorer'),selectizeInput('shift_zone','Zone comparable',choices=zone_choices,selected=as.character(z$PULocationID[which.min(z$rang_MSS)]))),
  layout_columns(card(card_header('Carte MSS · cliquer pour sélectionner une zone'),leafletOutput('shift_map',height='470px')),plotcard('Zones les plus changeantes','mss_rank','470px'),col_widths=c(7,5)),
  uiOutput('shift_summary'),layout_columns(plotcard('Contribution des variables au MSS','contrib_plot'),plotcard('Transitions jour → nuit (partition de référence)','transition_plot'),col_widths=c(6,6)),
  layout_columns(plotcard('Zones changeant de classe · par arrondissement','borough_shift_plot'),plotcard('Distribution du MSS · classe stable ou changeante','mss_dist_plot'),col_widths=c(6,6)),
  card(card_header('Comparaison appariée jour / nuit · médianes et tests de Wilcoxon'),DTOutput('paired_table')),
  card(card_header('Classement complet · filtrer, trier, exporter'),DTOutput('mss_table')),downloadButton('download_mss','Exporter le classement CSV')),
nav_panel('Simulateur',value='sim',
  section_intro('06 / PULSE SIMULATOR','Et si le profil changeait ?','Explorer les probabilités du modèle entraîné, sans prédire la demande future.'),
  card(card_header('Expérience contrefactuelle descriptive'),p('Modifier un profil hypothétique dans les plages observées. Le modèle estime les probabilités d’appartenance ; il ne prédit pas la demande future et ne démontre aucun effet causal.'),uiOutput('model_info'),uiOutput('sim_controls')),
  uiOutput('sim_summary'),layout_columns(plotcard('Probabilités d’appartenance','sim_prob'),plotcard('Profil hypothétique standardisé','sim_z'),col_widths=c(6,6))),
nav_panel('PulseTrust',value='robust',section_intro('07 / PULSE TRUST','Évaluer la robustesse','Distinguer stabilité à seuil fixe et concordance entre scénarios.'),uiOutput('sens_note'),layout_columns(plotcard('Stabilité des partitions (ARI)','sens_ari'),plotcard('Stabilité du classement MSS','sens_mss'),col_widths=c(6,6)),layout_columns(plotcard('Concordance avec le seuil 30 (ARI)','sens_agree'),plotcard('Couverture selon le seuil','sens_coverage'),col_widths=c(6,6)),card(card_header('Synthèse des scénarios'),DTOutput('sens_table'))),
nav_panel('Galerie',value='gallery',section_intro('08 / PULSE VIEW','Bibliothèque scientifique','Figures originales du pipeline de référence, consultables sans recalcul.'),uiOutput('gallery_ui')),
footer=div(class='footer','URBIPULSE · Chaima KACEM · Oumaima MRHIR · Yousra DOUMAS · Master 2 IDEAL · ',tags$a(href='https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page',target='_blank','Source des données')))
server <- function(input,output,session) {
  gg <- function(p) ggplotly(p+base_theme,tooltip=c('text','x','y')) |> layout(font=list(family='Arial',color='#101E30'),paper_bgcolor='white',plot_bgcolor='white',hoverlabel=list(bgcolor='#101E30',font=list(color='white'))) |> config(displaylogo=FALSE,responsive=TRUE)
  tbl <- function(df,page=10) datatable(df,rownames=FALSE,filter='top',options=list(pageLength=page,scrollX=TRUE,autoWidth=TRUE),class='compact stripe hover')
  total <- q$n_avant[1]; cleaned <- tail(q$n_apres,1)
  output$kpi_total <- renderUI(metric('Courses brutes',fmt(total),'Volume de la source'))
  output$kpi_clean <- renderUI(metric('Courses conservées',fmt(cleaned),paste(percent(100*cleaned/total),'du volume initial')))
  output$kpi_profiles <- renderUI(metric('Profils fiables',fmt(nrow(s)),paste('sur',nrow(p),'profils zone × période')))
  output$kpi_change <- renderUI(metric('Zones changeant de classe',percent(100*mean(z$change)),paste(sum(z$change),'/',nrow(z),'zones comparables')))
  output$quality_plot <- renderPlotly(gg(ggplot(q,aes(n_supprimes,reorder(regle,n_supprimes),text=paste(critere,'<br>',fmt(n_supprimes))))+geom_col(fill='#D9A719')+labs(x='Courses exclues',y=NULL)))
  output$borough_plot <- renderPlotly({b<-p |> group_by(borough) |> summarise(n=sum(n_trajets,na.rm=TRUE),.groups='drop');gg(ggplot(b,aes(n,reorder(borough,n)))+geom_col(fill='#1D9A91')+labs(x='Courses dans les profils (fiables ou non)',y=NULL))})
  output$quality_table<-renderDT(tbl(q)); output$schema_table<-renderDT(tbl(schema))
  filtered <- reactive({a<-prof; if(input$period!='all') a<-filter(a,periode==input$period); if(input$borough!='all') a<-filter(a,borough==input$borough); a$cl<-factor(a[[paste0('cluster_',input$method)]]);a})
  output$pca_plot<-renderPlotly({a<-filtered();validate(need(nrow(a)>0,'Aucun profil pour ces filtres.'));gg(ggplot(a,aes(PC1,PC2,color=cl,shape=periode,text=paste(zone,borough,periode,sep='<br>')))+geom_point(size=2.8,alpha=.8)+scale_color_manual(values=cluster_pal(as.integer(as.character(a$cl))))+labs(color='Groupe',shape='Période',x=paste0('PC1 (',percent(100*pv$part_variance[1]),')'),y=paste0('PC2 (',percent(100*pv$part_variance[2]),')')))})
  output$count_plot<-renderPlotly({a<-filtered();validate(need(nrow(a)>0,'Aucun profil pour ces filtres.'));gg(ggplot(a,aes(cl,fill=cl))+geom_bar()+scale_fill_manual(values=cluster_pal(as.integer(as.character(a$cl))))+labs(x='Groupe (0 = bruit DBSCAN)',y='Profils')+guides(fill='none'))})
  output$cluster_table<-renderDT(tbl(if(input$method=='EM') emprof else dbprof));output$compare_table<-renderDT(tbl(cmp))
  base_map <- function(g) leaflet(g,options=leafletOptions(preferCanvas=TRUE)) |> addTiles(group='Fond OSM') |> fitBounds(-74.27,40.48,-73.68,40.93) |> addLayersControl(overlayGroups='Fond OSM',options=layersControlOptions(collapsed=TRUE))
  output$cluster_map<-renderLeaflet({a<-filter(prof,periode==input$map_period); if(input$borough!='all')a<-filter(a,borough==input$borough); col<-paste0('cluster_',input$method); g<-left_join(geo,select(a,PULocationID,all_of(col)),by=c('LocationID'='PULocationID')); g$cl<-as.character(g[[col]]); pal<-cluster_pal(a[[col]]);g$fill<-unname(pal[g$cl]);g$fill[is.na(g$fill)]<-'#CBD5E1'; lbl<-paste(ifelse(is.na(g$zone),g$LocationID,g$zone),'·',ifelse(is.na(g$cl),'Non classé',paste('Groupe',g$cl))); base_map(g)|>addPolygons(layerId=~as.character(LocationID),fillColor=~fill,fillOpacity=.78,color='white',weight=.7,label=lbl,highlightOptions=highlightOptions(weight=2,color='#14233a',bringToFront=TRUE))|>addLegend(position='bottomright',colors=c(unname(pal),'#CBD5E1'),labels=c(paste('Groupe',names(pal)),'Non classé'),title=input$method)})
  output$shift_map<-renderLeaflet({g<-left_join(geo,select(z,PULocationID,MSS),by=c('LocationID'='PULocationID'));pal<-colorNumeric(c('#E8F4F2','#1D9A91','#134E4A'),domain=z$MSS,na.color='#CBD5E1');base_map(g)|>addPolygons(layerId=~as.character(LocationID),fillColor=~pal(MSS),fillOpacity=.82,color='white',weight=.7,label=paste(g$zone,ifelse(is.na(g$MSS),'Non comparable',paste('MSS',fmt(g$MSS,2)))),highlightOptions=highlightOptions(weight=2,color='#14233a',bringToFront=TRUE))|>addLegend(pal=pal,values=z$MSS,title='MSS',position='bottomright')})
  select_zone <- function(id,tab=NULL){if(is.null(id))return(); if(id %in% zone_choices){updateSelectizeInput(session,'zone',selected=id);updateSelectizeInput(session,'shift_zone',selected=id);if(!is.null(tab))nav_select('tab',tab,session=session)}else showNotification('Cette zone ne possède pas deux profils fiables.',type='warning')}
  observeEvent(input$zone,{if(!identical(input$zone,input$shift_zone))updateSelectizeInput(session,'shift_zone',selected=input$zone)},ignoreInit=TRUE)
  observeEvent(input$shift_zone,{if(!identical(input$zone,input$shift_zone))updateSelectizeInput(session,'zone',selected=input$shift_zone)},ignoreInit=TRUE)
  observeEvent(input$cluster_map_shape_click,select_zone(input$cluster_map_shape_click$id,'dna'))
  observeEvent(input$shift_map_shape_click,select_zone(input$shift_map_shape_click$id))
  zz<-reactive({req(input$zone);filter(z,PULocationID==as.integer(input$zone))}); cc<-reactive(contrib(zz()$PULocationID))
  output$zone_metrics<-renderUI({a<-zz();div(class='metric-grid',metric('Zone',a$zone,a$borough),metric('Classe de référence · jour',a$cluster_jour),metric('Classe de référence · nuit',a$cluster_nuit,if(a$change)'Transition de classe' else 'Classe stable'),metric('Mobility Shift Score',fmt(a$MSS,2),paste('Rang',a$rang_MSS,'/',nrow(z))))})
  output$dna_plot<-renderPlotly({a<-cc(); b<-pivot_longer(a,c(jour,nuit),names_to='periode',values_to='valeur');gg(ggplot(b,aes(valeur,libelle,color=periode))+geom_vline(xintercept=0,linetype=2,color='#94a3b8')+geom_segment(data=a,aes(x=jour,xend=nuit,y=libelle,yend=libelle),inherit.aes=FALSE,color='#94a3b8',linewidth=1)+geom_point(size=4)+scale_color_manual(values=c(jour='#D9A719',nuit='#4776C5'))+labs(x='Score standardisé',y=NULL,color='Période'))})
  dna_data<-reactive({a<-filter(raw,PULocationID==zz()$PULocationID); b<-pivot_longer(a,all_of(vars),names_to='variable',values_to='valeur'); b$valeur[b$variable=='taux_trajets_longs']<-100*b$valeur[b$variable=='taux_trajets_longs'];b<-select(b,variable,periode,valeur)|>pivot_wider(names_from=periode,values_from=valeur);b$variable<-unname(labels[b$variable]);b})
  output$dna_table<-renderDT(tbl(dna_data()|>mutate(across(where(is.numeric),~round(.x,3))),4))
  output$dna_clusters<-renderUI({a<-filter(prof,PULocationID==zz()$PULocationID);div(class='nav-note',paste(paste(a$periode,': EM',a$cluster_EM,'· DBSCAN',a$cluster_DBSCAN,ifelse(a$bruit,'(bruit)','')),collapse=' | '))})
  output$prob_plot<-renderPlotly({a<-filter(e,PULocationID==zz()$PULocationID); b<-pivot_longer(a,matches('^prob_[0-9]+$'),names_to='classe',values_to='prob');gg(ggplot(b,aes(classe,100*prob,fill=periode))+geom_col(position='dodge')+scale_fill_manual(values=c(jour='#D9A719',nuit='#4776C5'))+labs(x='Classe EM',y='Probabilité (%)',fill='Période'))})
  output$download_zone<-downloadHandler(filename=function()paste0('mobility_dna_',zz()$PULocationID,'.csv'),content=function(file)write_csv(cc()|>mutate(PULocationID=zz()$PULocationID,zone=zz()$zone,MSS=zz()$MSS),file))
  output$mss_rank<-renderPlotly({a<-z|>arrange(rang_MSS)|>slice_head(n=15);gg(ggplot(a,aes(MSS,reorder(zone,MSS)))+geom_col(fill='#1D9A91')+labs(x='MSS',y=NULL))})
  output$shift_summary<-renderUI({a<-zz();b<-cc(); top<-b$libelle[b$contribution==max(b$contribution)];div(class='insight',h3(paste('Shift Explainer ·',a$zone)),p(paste('MSS',fmt(a$MSS,4),'· Rang',a$rang_MSS,'sur',nrow(z))),p(if(sum(b$carre)==0)'Les deux vecteurs standardisés sont identiques.' else paste(paste(top,collapse=' / '),'représente',percent(max(b$contribution)),'de la distance au carré. Il s’agit d’une contribution descriptive, non d’une cause.')))})
  output$contrib_plot<-renderPlotly({a<-cc();gg(ggplot(a,aes(contribution,reorder(libelle,contribution),text=paste('Écart nuit − jour :',fmt(delta,3))))+geom_col(fill='#1D9A91')+labs(x='Part de la distance au carré (%)',y=NULL))})
  output$transition_plot<-renderPlotly(gg(ggplot(tr,aes(factor(cluster_nuit),factor(cluster_jour),fill=n_zones))+geom_tile(color='white')+geom_text(aes(label=n_zones))+scale_fill_gradient(low='#E8F4F2',high='#1D766F')+labs(x='Classe nuit',y='Classe jour',fill='Zones')))
  output$mss_table<-renderDT(tbl(z|>arrange(rang_MSS))); output$download_mss<-downloadHandler(filename=function()'classement_MSS.csv',content=function(file)write_csv(z|>arrange(rang_MSS),file))
  output$model_info<-renderUI(div(class=if(is.null(model))'warning-note' else 'insight',model_status))
  output$sim_controls<-renderUI({if(is.null(model))return(NULL);tagList(lapply(vars,function(n){a<-raw[[n]];mult<-if(n=='taux_trajets_longs')100 else 1;sliderInput(paste0('sim_',n),labels[[n]],min=min(a)*mult,max=max(a)*mult,value=median(a)*mult,step=diff(range(a))*mult/500)}),actionButton('load_zone','Partir du profil de jour de la zone sélectionnée'))})
  observeEvent(input$load_zone,{a<-filter(raw,PULocationID==zz()$PULocationID,periode=='jour');for(n in vars)updateSliderInput(session,paste0('sim_',n),value=a[[n]]*ifelse(n=='taux_trajets_longs',100,1))})
  simx<-reactive({req(!is.null(model)); vals<-lapply(vars,function(n){val<-input[[paste0('sim_',n)]];req(!is.null(val));val/ifelse(n=='taux_trajets_longs',100,1)});names(vals)<-vars;transform_profiles(as.data.frame(vals))})
  simp<-reactive({pr<-predict(model,newdata=simx());list(cl=pr$classification[1],p=as.numeric(pr$z[1,]))})
  output$sim_summary<-renderUI({if(is.null(model))return(NULL);a<-simp();div(class='metric-grid',metric('Classe EM estimée',a$cl),metric('Probabilité maximale',percent(max(a$p)*100)),metric('Incertitude (1 − p max)',percent((1-max(a$p))*100),'Pas une mesure d’erreur observée'))})
  output$sim_prob<-renderPlotly({if(is.null(model)){validate(need(FALSE,model_status))};a<-simp();gg(ggplot(data.frame(cl=factor(seq_along(a$p)),p=100*a$p),aes(cl,p))+geom_col(fill='#D9A719')+labs(x='Classe EM',y='Probabilité (%)')+ylim(0,100))})
  output$sim_z<-renderPlotly({if(is.null(model)){validate(need(FALSE,model_status))};a<-data.frame(var=unname(labels[vars]),score=as.numeric(simx()));gg(ggplot(a,aes(score,var,fill=score>0))+geom_col()+geom_vline(xintercept=0,color='#94a3b8')+scale_fill_manual(values=c('#4776C5','#D9A719'))+guides(fill='none')+labs(x='Score standardisé',y=NULL))})
  output$sens_note<-renderUI(div(class='insight',if(is.null(sens))'Synthèse non fournie pour ce run. Définir NYC_DASHBOARD_SENSITIVITY vers le CSV correspondant.' else 'Comparaison des seuils minimaux de courses ; les rangs MSS sont comparés sur les zones communes.'))
  output$sens_ari<-renderPlotly({validate(need(!is.null(sens),'Synthèse indisponible'));a<-pivot_longer(sens,c(stabilite_EM,stabilite_DBSCAN),names_to='methode',values_to='ARI');gg(ggplot(a,aes(factor(seuil),ARI,color=methode,group=methode))+geom_line()+geom_point(size=3)+labs(x='Seuil',y='ARI moyen',color=NULL))})
  output$sens_mss<-renderPlotly({validate(need(!is.null(sens),'Synthèse indisponible'));gg(ggplot(sens,aes(factor(seuil),correlation_rangs_MSS_vs_30,group=1))+geom_line(color='#1D9A91')+geom_point(size=4,color='#1D9A91')+labs(x='Seuil',y='Spearman vs seuil 30'))})
  output$sens_table<-renderDT({validate(need(!is.null(sens),'Synthèse indisponible'));tbl(sens)})
  # Navigation produit : aucune duplication des calculs de référence.
  observeEvent(input$go_quality,nav_select('tab','quality',session=session)); observeEvent(input$go_shift,nav_select('tab','shift',session=session))
  observeEvent(input$go_trust,nav_select('tab','quality',session=session)); observeEvent(input$go_dna,nav_select('tab','dna',session=session))
  observeEvent(input$go_mss,nav_select('tab','shift',session=session)); observeEvent(input$go_view,nav_select('tab','clusters',session=session))
  output$home_total <- renderUI(metric('Courses enregistrées',fmt(total),'Source transactionnelle'))
  output$home_clean <- renderUI(metric('Taux de conservation',paste0(fmt(100*cleaned/total,2),' %'),paste(fmt(cleaned),'courses conservées')))
  output$home_profiles <- renderUI(metric('Signatures exploitables',fmt(nrow(s)),paste('sur',nrow(p),'profils possibles')))
  output$home_change <- renderUI(metric('Zones changeant de classe',paste0(fmt(100*mean(z$change),2),' %'),paste(sum(z$change),'sur',nrow(z),'zones comparables')))
  output$home_period <- renderPlotly({a<-p |> group_by(periode) |> summarise(n=sum(n_trajets,na.rm=TRUE),.groups='drop');gg(ggplot(a,aes(periode,n,fill=periode))+geom_col(width=.55)+scale_fill_manual(values=c(jour='#F5C518',nuit='#263A50'))+guides(fill='none')+labs(x=NULL,y='Courses conservées'))})
  output$home_shift <- renderPlotly({a<-data.frame(statut=c('Classe stable','Classe différente'),n=c(sum(!z$change),sum(z$change)));plot_ly(a,labels=~statut,values=~n,type='pie',hole=.66,marker=list(colors=c('#263A50','#F5C518')),textinfo='percent',hoverinfo='label+value+percent') |> layout(showlegend=TRUE,legend=list(orientation='h'),margin=list(t=10,b=55,l=10,r=10)) |> config(displaylogo=FALSE)})
  output$coverage_plot <- renderPlotly({a<-count(p,statut);gg(ggplot(a,aes(n,reorder(statut,n),fill=statut))+geom_col()+scale_fill_manual(values=setNames(rep(c('#1D9A91','#F5C518','#64748B'),length.out=nrow(a)),a$statut))+guides(fill='none')+labs(x='Nombre de profils',y=NULL))})
  output$retention_plot <- renderPlotly({a<-mutate(q,etape=seq_len(n()),pct=100*n_apres/total);gg(ggplot(a,aes(etape,pct,text=paste(regle,fmt(n_apres))))+geom_line(color='#1D9A91',linewidth=1)+geom_point(color='#1D9A91',size=3)+scale_x_continuous(breaks=a$etape)+labs(x='Étape du journal',y='Part du volume initial (%)'))})
  output$corr_plot <- renderPlotly({validate(need(!is.null(corr),'Fichier de corrélations indisponible pour ce run.'));a<-pivot_longer(corr,-variable,names_to='autre',values_to='r');gg(ggplot(a,aes(autre,variable,fill=r))+geom_tile(color='white')+geom_text(aes(label=round(r,2)),size=3)+scale_fill_gradient2(low='#4776C5',mid='white',high='#D86549',limits=c(-1,1))+labs(x=NULL,y=NULL,fill='ρ')+theme(axis.text.x=element_text(angle=30,hjust=1)))})
  output$variance_plot <- renderPlotly({a<-mutate(pv,pct=100*part_variance,cumul=cumsum(pct));gg(ggplot(a,aes(composante,pct))+geom_col(fill='#1D9A91',width=.6)+geom_line(aes(y=cumul,group=1),color='#D9A719',linewidth=1)+geom_point(aes(y=cumul),color='#D9A719',size=3)+labs(x='Composante',y='Variance (%) · cumul en jaune'))})
  output$distribution_plot <- renderPlotly({a<-pivot_longer(raw,all_of(vars),names_to='variable',values_to='valeur');a$valeur[a$variable=='taux_trajets_longs']<-100*a$valeur[a$variable=='taux_trajets_longs'];a$variable<-unname(labels[a$variable]);gg(ggplot(a,aes(periode,valeur,fill=periode))+geom_boxplot(outlier.alpha=.25)+facet_wrap(~variable,scales='free_y',ncol=2)+scale_fill_manual(values=c(jour='#F5C518',nuit='#4776C5'))+guides(fill='none')+labs(x=NULL,y=NULL))})
  output$loadings_plot <- renderPlotly({validate(need(!is.null(loads),'Fichier des loadings indisponible.'));a<-pivot_longer(loads,c(PC1,PC2),names_to='axe',values_to='loading');a$variable<-unname(labels[a$variable]);gg(ggplot(a,aes(loading,variable,fill=axe))+geom_col(position='dodge')+scale_fill_manual(values=c(PC1='#1D9A91',PC2='#F5C518'))+labs(x='Coefficient de l’axe',y=NULL,fill=NULL))})
  output$bic_plot <- renderPlotly({validate(need(!is.null(bic),'BIC indisponible.'));a<-pivot_longer(bic,c(BIC_reference,BIC_init_max),names_to='serie',values_to='BIC');gg(ggplot(a,aes(G,BIC,color=serie))+geom_line()+geom_point(size=3)+scale_color_manual(values=c(BIC_reference='#1D9A91',BIC_init_max='#D9A719'),labels=c(BIC_reference='Référence',BIC_init_max='Meilleure initialisation'))+scale_x_continuous(breaks=bic$G)+labs(x='Composantes G',y='BIC',color=NULL))})
  output$grid_plot <- renderPlotly({validate(need(!is.null(dbgrid),'Grille DBSCAN indisponible.'));gg(ggplot(dbgrid,aes(factor(eps),factor(minPts),fill=pct_bruit,text=paste('Groupes :',n_clusters,'<br>Silhouette :',silhouette_hors_bruit)))+geom_tile(color='white')+scale_fill_gradient(low='#E8F4F2',high='#087E7C')+labs(x='Epsilon',y='minPts',fill='Bruit (%)')+theme(axis.text.x=element_text(angle=45,hjust=1)))})
  output$boot_plot <- renderPlotly({validate(need(!is.null(boot),'Stabilité indisponible.'));a<-pivot_longer(boot,c(EM,DBSCAN),names_to='methode',values_to='ARI');gg(ggplot(a,aes(methode,ARI,fill=methode))+geom_boxplot(width=.45,alpha=.5)+geom_jitter(width=.12,height=0,alpha=.6)+scale_fill_manual(values=c(EM='#F5C518',DBSCAN='#1D9A91'))+guides(fill='none')+labs(x=NULL,y='ARI avec la référence'))})
  output$uncertainty_plot <- renderPlotly({a<-mutate(e,incertitude=1-prob_max);gg(ggplot(a,aes(factor(cluster_EM),incertitude,fill=factor(cluster_EM)))+geom_boxplot()+scale_fill_manual(values=cluster_pal(e$cluster_EM))+guides(fill='none')+labs(x='Groupe EM',y='1 − probabilité maximale'))})
  output$borough_shift_plot <- renderPlotly({validate(need(!is.null(borough_shift),'Synthèse par arrondissement indisponible.'));gg(ggplot(borough_shift,aes(pct_changent,reorder(borough,pct_changent),text=paste(n_zones,'zones comparables')))+geom_col(fill='#1D9A91')+scale_x_continuous(limits=c(0,100))+labs(x='Zones changeant de classe (%)',y=NULL))})
  output$mss_dist_plot <- renderPlotly({a<-mutate(z,statut=ifelse(change,'Classe différente','Classe stable'));gg(ggplot(a,aes(MSS,fill=statut))+geom_histogram(bins=22,position='identity',alpha=.6)+scale_fill_manual(values=c('Classe différente'='#D9A719','Classe stable'='#263A50'))+labs(x='MSS',y='Zones',fill=NULL))})
  output$paired_table <- renderDT({validate(need(!is.null(paired),'Comparaison appariée indisponible.'));tbl(paired)})
  output$sens_agree <- renderPlotly({validate(need(!is.null(sens),'Synthèse indisponible'));a<-pivot_longer(sens,c(ARI_EM_vs_30,ARI_DBSCAN_vs_30_bruit_inclus),names_to='methode',values_to='ARI');gg(ggplot(a,aes(factor(seuil),ARI,color=methode,group=methode))+geom_line()+geom_point(size=3)+scale_color_manual(values=c(ARI_EM_vs_30='#D9A719',ARI_DBSCAN_vs_30_bruit_inclus='#1D9A91'),labels=c(ARI_EM_vs_30='EM',ARI_DBSCAN_vs_30_bruit_inclus='DBSCAN'))+labs(x='Seuil',y='ARI vs 30',color=NULL))})
  output$sens_coverage <- renderPlotly({validate(need(!is.null(sens),'Synthèse indisponible'));a<-pivot_longer(sens,c(profils_fiables,zones_comparables),names_to='population',values_to='n');gg(ggplot(a,aes(factor(seuil),n,fill=population))+geom_col(position='dodge')+scale_fill_manual(values=c(profils_fiables='#1D9A91',zones_comparables='#F5C518'),labels=c(profils_fiables='Profils fiables',zones_comparables='Zones comparables'))+labs(x='Seuil',y='Effectif',fill=NULL))})
  output$gallery_ui <- renderUI({
    if(!reference)return(div(class='warning-note','Galerie de référence masquée : les figures archivées ne correspondent pas nécessairement à ce run.'))
    present<-names(figure_names)[file.exists(file.path('www','figures',names(figure_names)))]
    if(!length(present))return(div(class='warning-note','Aucune figure archivée disponible. Les graphiques interactifs restent accessibles.'))
    tagList(div(class='nav-note',paste(length(present),'figures originales · archive figures.zip · cliquer pour ouvrir en pleine résolution.')),div(class='gallery-grid',lapply(present,function(n)div(class='gallery-item',tags$a(href=paste0('figures/',n),target='_blank',rel='noopener',tags$img(src=paste0('figures/',n),alt=unname(figure_names[n]),loading='lazy')),h3(unname(figure_names[n]))))))
  })

}
shinyApp(ui,server)

