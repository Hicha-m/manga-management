# Interface, parcours et états dégradés

## Principes

Bibliothèque personnelle au centre ; interface rapide, orientée lecture et reprise. Afficher la donnée locale immédiatement. L'état de synchronisation ne doit pas masquer les titres ou bloquer une saisie. Prévoir Windows, Android, clavier, tactile et lecteur d'écran dès les composants communs.

Aucun design Figma spécifique n'a été fourni pour ce projet dans cette livraison. Ne pas réutiliser le Figma de gestion de candidatures en présumant qu'il concerne cette application.

## Navigation proposée

Bibliothèque, recherche/ajout, import, synchronisation et réglages. Notes et listes deviennent des sections après leur livraison ; éviter d'afficher des boutons IA inactifs pendant des mois. Windows : panneau/navigation adaptés au large écran ; Android : barre basse ou drawer limité et fiche dédiée.

## Écran bibliothèque

Cartes ou lignes compactes : titre, type, statut de lecture, progression et cover miniature facultative. Recherche locale, filtres type/état/genres/tags disponibles, tri titre/récence. Dernier choix conservé. 10 000 entrées par virtualisation/pagination, thumbnails demandées seulement pour éléments proches du viewport.

Actions courantes : ouvrir, +1/−1, saisir chapitre, changer statut, retirer. Confirmer les actions risquant de perdre une note privée ; une simple progression réversible n'a pas besoin de popup à chaque clic. Accessibilité clavier pour sélectionner et éditer.

Badge « à synchroniser » ou bandeau offline discret. Compteurs différenciés : total bibliothèque, œuvres provisoires, conflits en revue, éléments classés. Aucun score moyen automatique à partir de rangs incomparables.

## Fiche œuvre

Séparer titre principal/alt titles et métadonnées globales de « Ma lecture ». Afficher progression, état et boutons faciles à utiliser. Description dans langue disponible avec provenance accessible ; couvertures secondaires paginées, pas toutes chargées.

Actualiser : dernière vérification lisible et bouton, puis « en attente », « actualisation en cours », résultat ou erreur. Une cover cassée affiche placeholder ; données conservées. Ne pas faire clignoter la fiche entière pendant un refresh.

Entrée provisoire : titre privé, progression et notes utilisables ; message « correspondance à confirmer », action vers les candidats. Éviter une page vide tant que catalogue incomplet.

## Recherche / ajout

Résultats locaux d'abord ; résultats distants supplémentaires en ligne. Distinguer « aucun résultat local » et « recherche distante indisponible ». Recherche tolérante aux variantes, type et détails visibles pour choisir un homonyme. Si aucun candidat, ajout provisoire autorisé.

Pas d'auto-ajout de milliers de titres à la bibliothèque lorsque l'utilisateur cherche un seul manga. Une recherche ne doit pas imposer un téléchargement complet catalogue.

## Import

Choisir fichier → aperçu/encodage/separateur → mapping colonnes → mode d'import → confirmation → traitement en arrière-plan → bilan. Rester navigable. Afficher parsing, validation, matching et application comme phases distinctes plutôt qu'un pourcentage inventé.

Les erreurs sont listées par ligne ; cas ambigus peuvent être revus plus tard. Annulation indique les lignes déjà appliquées. Import commencé offline peut rester local en attendant catalogue/API.

## Synchronisation et conflits

Résumé par source/appareil, dernier succès, opérations en attente, auth à renouveler et conflits. Progressions concurrentes : arbitrage automatique dernière modification gagnante, sans dialogue obligatoire. Historique paginé des modifications et valeurs écartées, avec source/appareil, dates et motif ; reprendre une ancienne valeur crée une nouvelle modification. Limite initiale proposée de 1 000 opérations par compte, voir ADR-020. Les choix manuels de matching et les conflits futurs de notes/listes restent distincts.

Ne pas présenter `received_at` comme date de modification réelle. Montrer « ordre de modification inconnu » si c'est le cas. Le transport retry normal ne génère pas une notification anxiogène à chaque tentative.

## Notes futures

Onglet « Ma note globale » modifiable librement ; notes spécifiques facultatives avec position/plage et titre. Prévisualisation et autosave locale avec indicateur « enregistré » seulement après commit. Historique si conflit ou correction.

Option explicite de frontière de spoiler ; pas de promesse « aucun spoiler » parce qu'une note a été écrite au chapitre 82. Le produit aide à répondre « de quoi parle ce manga ? » sans forcer un résumé chapitre par chapitre.

## Tier lists et tops futurs

Catégories personnalisables : nom/couleur/ordre, déplacement des œuvres et ordre à l'intérieur. Drag/drop desktop, actions « déplacer vers… », « monter/descendre » disponibles au clavier et mobile. Une opération de move indique voisins et revision, pas un remplacement massif de toute la liste.

Grand volume : vues compactes, recherche dans liste, tiers repliables et virtualization ; possibilité de limiter sa sélection à top 100 ou subset sans classer tout le catalogue. Plusieurs contextes par genre/tag ; labels n'affectant pas l'analyse de rang.

Capacité atteinte : expliquer et proposer remplacement explicite. Aucune suppression silencieuse. L'absence de classement reste « non classé ».

## États minimum par écran

| Écran | États à dessiner/tester |
| --- | --- |
| Bibliothèque | Vide, chargée, offline, import actif, erreur locale, conflit |
| Recherche | Initiale, chargement distant, résultats, aucun local, aucun distant, indisponible |
| Fiche | Complète, partielle, provisoire, cover cassée, refresh en attente/erreur |
| Auth | Connexion, credentials invalides, session expirée, réseau absent |
| Import | Preview, erreur fichier, traitement, annulé partiel, bilan, reprise |
| Matching | Candidats, insuffisant, choisi, aucun candidat, résolution concurrente |
| Notes | Vide, édition, enregistré localement, sync pending, conflit |
| Listes | Vide, partielle, grand volume, déplacement, capacity, concurrence |

## Accessibilité et responsive

Contraste, tailles de texte système, focus visible, labels lecteurs d'écran, pas de sens porté par couleur seule. Contrôles tactiles suffisants ; pas de hover indispensable sur Android. Images décoratives exclues du bruit vocal. Réduire motion et loaders animés selon préférences système.

## Messages

Employer termes usuels « à synchroniser », « correspondance à confirmer », « dernière vérification », « actualisation ». Hashes, run_id, lease et manifests apparaissent dans diagnostic/provenance avancés, pas dans le parcours quotidien. Une erreur inclut action utile, pas un dump serveur.
