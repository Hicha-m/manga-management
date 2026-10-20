# Rapprochement des œuvres et correction des associations

## Objectif

Associer titres/IDs externes et imports privés à une œuvre canonique avec preuves et version, tout en limitant les mauvaises fusions. L'import doit continuer pendant que certaines lignes attendent une résolution.

## Niveaux d'identité

1. ID canonique de notre catalogue, interne et stable.
2. `(source, external_id)` unique dans un fournisseur.
3. Identité de ligne import ou entrée personnelle provisoire.

Un ID d'un fournisseur n'est pas unique entre fournisseurs. Les liens croisés donnés par une source constituent une preuve forte mais restent validés : format/source, œuvre cible, contradictions et provenance.

## Recherche de candidats

D'abord bindings existants et IDs fiables, puis titres principaux/alternatifs normalisés. Ne pas comparer toutes les paires de 500 000 œuvres. Index par normalisation, langue, type, année et auteurs disponibles ; retrieval borné de candidats puis scoring.

Dans un CSV titre+chapitre, le chapitre n'est pas une preuve d'identité. Auteur/année/description manquants restent inconnus ; ne pas leur attribuer un score zéro qui punirait toutes les données incomplètes, ni un score un qui donnerait une fausse confiance.

## Normalisation

Conserver titre original. Produire une forme NFC, casse normalisée, espaces réduits et une forme de recherche éventuellement sans accents. Ponctuation et translittération contrôlées et versionnées. Les suffixes numériques, « Part 2 », « season », « remake » ou « novel » sont des indices distinctifs, pas du bruit à supprimer systématiquement.

Journaliser normalizer_version/config. Des titres différents peuvent converger vers la même forme ; cette collision génère des candidats, pas une union d'identités.

## Caractéristiques proposées

| Caractéristique | Utilité | Risque |
| --- | --- | --- |
| Identifiant/lien croisé vérifié | Identité forte | Lien source erroné ou autre média |
| Titres et alt titles | Similarité lexicale | Homonymes, suite |
| Auteurs et rôles | Désambiguïsation | Homonymes, noms romanisés différemment |
| Type/support | Évite roman/BD/adaptation | Typologie fournisseur incompatible |
| Année et pays/langue initiale | Contexte | Dates réédition vs première publication |
| Description nettoyée | Aide sur cas riches | Traduction, spoilers, bruit |
| Relations suite/adaptation | Contradiction structurante | Données parfois absentes |

Les poids, exclusions et seuils appartiennent à la configuration versionnée. Les contradictions fortes peuvent forcer revue même avec similarité élevée. Aucun seuil numérique n'est validé ici.

## Score et confiance

Commencer par score de ranking, features connues et marge entre meilleur/deuxième candidat. Un score `0.982` n'est pas une probabilité de 98,2 % sans calibration sur jeu étiqueté.

Sauvegarder features, valeurs manquantes, contributions, poids, candidats considérés, version et snapshot. Une note de « qualité » est également une heuristique tant qu'elle n'est pas validée. L'UI peut dire « correspondance forte à vérifier », pas « 99 % certain » sans preuve.

## Décisions

`AUTO_MATCHED` : uniquement après précision mesurée et absence de contradiction. `NEEDS_REVIEW` : candidats plausibles proches, données insuffisantes ou conflit. `MANUAL_MATCHED` : choix explicite. `UNMATCHED` : aucune preuve suffisante ; entrée provisoire conservée. `REJECTED` : candidat refusé enregistré pour ne pas le reproposer en boucle.

Une résolution manuelle par utilisateur affecte son association ; elle ne lui permet pas de fusionner sans contrôle tout le catalogue global. Une correction globale nécessite une procédure technique auditée et un plan de déplacement.

## UI de revue

Comparer titre, type, auteurs, année, source et cover utile, avec raisons. Actions : sélectionner, aucun de ces candidats, garder provisoire, chercher autrement, revoir plus tard. Ne pas obliger à résoudre 10 000 lignes avant d'utiliser l'app. Filtrer les rares cas nécessitant attention.

## Fusions et divisions

Association d'une source à une œuvre et fusion de deux œuvres canoniques sont des opérations distinctes. Une fusion crée audit et redirection ; maintenir les IDs externes et permettre de reconstruire les associations précédentes.

Pour un utilisateur possédant les deux œuvres fusionnées : conserver toutes les notes et décisions ; progression ne prend pas automatiquement MAX si les entrées avaient déjà des modifications ordinaires. Présenter conflit ou appliquer une règle validée avec historique. Listes/tops n'ont pas d'items duplicatifs silencieusement supprimés.

Une erreur révélée plus tard doit permettre détacher une SourceWork et réassocier les entrées concernées. Conserver mapping avant/après, raison et révisions. La division peut demander une revue si les données mélangées ne sont plus attribuables avec certitude.

## Évaluation

Construire jeu synthétique et étiqueté avec homonymes, variantes romaji, accents, suites, adaptations, années erronées, IDs croisés, CSV minimal et langues multiples. Mesurer précision auto-match, taux de mauvaise fusion, recall candidates, taux de revue et temps par 10 000 lignes. Privilégier précision élevée pour publication automatique ; l'absence de match est moins coûteuse qu'une mauvaise fusion.

Les sorties de test gardent commit/config/seed/snapshot. Une amélioration de recall ne suffit pas si les faux positifs augmentent. Échantillonner les décisions auto-match pour audit, sans transformer l'utilisateur en annotateur permanent.
