| indicateur | EM | DBSCAN | note |
|---|---|---|---|
| Nombre de clusters | 6 | 2 | DBSCAN : hors bruit |
| Taille des clusters (min a max) | 6 a 141 | 4 a 395 |  |
| Profils non affectes (bruit) | 0 (0 %) | 69 (14.7 %) | un point bruit n'est pas une erreur |
| Silhouette (tous les points) | 0.211 | n/a | DBSCAN non comparable sur tous les points |
| Silhouette (points regroupes par DBSCAN) | 0.244 | 0.338 | meme population : comparaison possible |
| Davies-Bouldin (points regroupes) | 1.192 | 0.586 | plus bas = mieux |
| Calinski-Harabasz (points regroupes) | 265.360 | 12.877 | plus haut = mieux |
| Davies-Bouldin (tous les points) | 1.130 | n/a | plus bas = mieux |
| Calinski-Harabasz (tous les points) | 188.398 | n/a | plus haut = mieux |
| BIC | -3051.797 | n/a | propre au modele de melange |
| Stabilite : ARI moyen (50 sous-echantillons de 80 %) | 0.671 | 0.832 | moyenne sur les tirages reussis ; DBSCAN : le bruit compte comme un groupe |
| Stabilite : tirages ou l'ajustement echoue | 1 / 50 | 0 / 50 | un echec EM signale un modele fragile (groupe trop petit, covariance singuliere) |
| ARI EM / DBSCAN (points regroupes) | 0.001 | (idem) | accord entre les deux partitions |
| NMI EM / DBSCAN (points regroupes) | 0.019 | (idem) |  |
| Validation externe : ARI avec service_zone | 0.250 | -0.013 | service_zone non utilisee pour l'entrainement ; DBSCAN hors bruit |
| Validation externe : ARI avec service_zone (points regroupes) | 0.273 | -0.013 | meme population |
| Validation externe : NMI avec service_zone (points regroupes) | 0.435 | 0.009 |  |
| Interpretabilite | voir 05_EM_profils.png | voir 06_DBSCAN_profils.png | lecture a faire a la main, a discuter dans le rapport |
