| indicateur | EM | DBSCAN | note |
|---|---|---|---|
| Nombre de clusters | 5 | 2 | DBSCAN : hors bruit |
| Taille des clusters (min a max) | 23 a 149 | 3 a 441 |  |
| Profils non affectes (bruit) | 0 (0 %) | 14 (3.1 %) | un point bruit n'est pas une erreur |
| Silhouette (tous les points) | 0.260 | n/a | DBSCAN non comparable sur tous les points |
| Silhouette (points regroupes par DBSCAN) | 0.219 | 0.313 | meme population : comparaison possible |
| Davies-Bouldin (points regroupes) | 1.606 | 0.663 | plus bas = mieux |
| Calinski-Harabasz (points regroupes) | 218.182 | 9.058 | plus haut = mieux |
| Davies-Bouldin (tous les points) | 1.739 | n/a | plus bas = mieux |
| Calinski-Harabasz (tous les points) | 193.024 | n/a | plus haut = mieux |
| BIC | -3043.053 | n/a | propre au modele de melange |
| Stabilite : ARI moyen (50 sous-echantillons de 80 %) | 0.726 | 0.831 | moyenne sur les tirages reussis ; DBSCAN : le bruit compte comme un groupe |
| Stabilite : tirages ou l'ajustement echoue | 0 / 50 | 0 / 50 | un echec EM signale un modele fragile (groupe trop petit, covariance singuliere) |
| ARI EM / DBSCAN (points regroupes) | -0.002 | (idem) | accord entre les deux partitions |
| NMI EM / DBSCAN (points regroupes) | 0.011 | (idem) |  |
| Validation externe : ARI avec service_zone | 0.279 | -0.009 | service_zone non utilisee pour l'entrainement ; DBSCAN hors bruit |
| Validation externe : ARI avec service_zone (points regroupes) | 0.278 | -0.009 | meme population |
| Validation externe : NMI avec service_zone (points regroupes) | 0.417 | 0.006 |  |
| Interpretabilite | voir 05_EM_profils.png | voir 06_DBSCAN_profils.png | lecture a faire a la main, a discuter dans le rapport |
