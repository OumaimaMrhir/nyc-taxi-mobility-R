| indicateur | EM | DBSCAN | note |
|---|---|---|---|
| Nombre de clusters | 5 | 2 | DBSCAN : hors bruit |
| Taille des clusters (min a max) | 23 a 138 | 6 a 373 |  |
| Profils non affectes (bruit) | 0 (0 %) | 65 (14.6 %) | un point bruit n'est pas une erreur |
| Silhouette (tous les points) | 0.274 | n/a | DBSCAN non comparable sur tous les points |
| Silhouette (points regroupes par DBSCAN) | 0.278 | 0.102 | meme population : comparaison possible |
| Davies-Bouldin (points regroupes) | 1.681 | 0.987 | plus bas = mieux |
| Calinski-Harabasz (points regroupes) | 247.186 | 7.405 | plus haut = mieux |
| Davies-Bouldin (tous les points) | 1.759 | n/a | plus bas = mieux |
| Calinski-Harabasz (tous les points) | 195.325 | n/a | plus haut = mieux |
| BIC | -3011.925 | n/a | propre au modele de melange |
| Stabilite : ARI moyen (50 sous-echantillons de 80 %) | 0.727 | 0.703 | moyenne sur les tirages reussis ; DBSCAN : le bruit compte comme un groupe |
| Stabilite : tirages ou l'ajustement echoue | 0 / 50 | 0 / 50 | un echec EM signale un modele fragile (groupe trop petit, covariance singuliere) |
| ARI EM / DBSCAN (points regroupes) | 0.002 | (idem) | accord entre les deux partitions |
| NMI EM / DBSCAN (points regroupes) | 0.029 | (idem) |  |
| Validation externe : ARI avec service_zone | 0.268 | -0.020 | service_zone non utilisee pour l'entrainement ; DBSCAN hors bruit |
| Validation externe : ARI avec service_zone (points regroupes) | 0.296 | -0.020 | meme population |
| Validation externe : NMI avec service_zone (points regroupes) | 0.445 | 0.015 |  |
| Interpretabilite | voir 05_EM_profils.png | voir 06_DBSCAN_profils.png | lecture a faire a la main, a discuter dans le rapport |
