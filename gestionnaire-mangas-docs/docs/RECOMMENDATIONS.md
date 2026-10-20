# Notes, préférences, recommandations et RAG futurs

## Statut

Vision utilisateur à préparer dans le modèle, sans développer toute la couche IA au MVP. Pas de modèle/provider choisi. Le serveur 1 Go ne doit pas héberger une grosse inférence locale. Worker externe ou API éventuelle selon mesures et politique de données.

## Préférences : vrais classements

Le système de catégories n'est pas limité à trois réactions. Chaque utilisateur crée ses listes et tiers, choisit leurs noms/couleurs et leur ordre ; chaque œuvre peut être ordonnée dans son tier. Le classement reste ordinal, dépendant de ce qui a été lu et de son contexte.

Un `A` peut devenir `B` après nouvelles lectures. Conserver versions et temps de modification pour comparer les recommandations avant/après. Un Top100, Top Fantasy et Top Combats n'ont pas la même portée ; ne pas mélanger leur rang comme s'il était global.

## Grandes listes

10 000 œuvres peuvent être stockées aisément comme relations/rangs, mais leur présentation et classement manuel peuvent être lourds. Affichage compact/virtualisé et classement partiel sont les solutions initiales ; pas obligation d'une gigantesque mosaïque de covers. La difficulté de place concerne d'abord l'écran et le travail utilisateur, puis les images, pas quelques IDs de liste.

## Notes personnelles

Globale : texte libre décrivant l'idée de l'œuvre, évolutif et éditable à tout moment. Spécifiques : chapitre/plage/arc, facultatifs. Elles expriment souvenirs et goûts, pas une encyclopédie objective. Les conserver comme texte utilisateur avec versions, plutôt que les réécrire silencieusement via LLM.

Une analyse de notes peut proposer tags/sentiments/preference features ; résultat dérivé, versionné, avec liens vers extraits et incertitude. L'utilisateur peut corriger/refuser. Une note décrivant une scène violente ne prouve pas qu'il aime la violence.

## Signaux possibles

| Signal | Interprétation prudente |
| --- | --- |
| Rang dans liste/tier | Préférence forte dans ce contexte |
| Top100/Top10 | Sélection délibérée, contexte à conserver |
| Tags personnels appréciés | Signal explicite si intention connue |
| Note enthousiaste | Signal textuel possible, extraction incertaine |
| Progression élevée / terminé | Engagement, pas automatiquement affection |
| Abandon | Déception possible, mais fatigue/manque temps possibles |
| Présence bibliothèque | Intérêt ou simple projet de lecture |
| Non évalué | Inconnu ; jamais mauvais par défaut |

Poids à définir/mesurer, pas formule magique imposée maintenant. Respecter exclusion « déjà lu », langue/type et tags indésirables quand explicites.

## Baseline avant IA

Premier moteur : filtres, similarité tags/auteurs/contextes, choix des œuvres classées positivement et diversification. Expliquer les facteurs réellement calculés. Une décomposition additive n'est pertinente que si le modèle est additif ; ne pas inventer `+0.31` pour un modèle opaque sans méthode d'attribution validée.

Score de ranking ≠ probabilité que l'utilisateur aime. Afficher rang/raison plutôt qu'un « 94 % » non calibré. Popularité/nouveauté peuvent être options, pas dominantes au détriment des goûts.

## Snapshots et runs

Un run conserve user preference revisions, œuvres/features/descriptions versions, pool candidats et exclusions, algorithm/code/config/model/prompt, seed si applicable, résultats ordonnés, raisons et temps/coût. Snapshot par manifest de références immuables pour éviter copie entière catalogue à chaque run.

Le snapshot doit inclure données réellement utilisées, pas seulement date `2028-04-17`. Une reconstruction à cette date n'est possible que si versions correspondantes existent. Suppression utilisateur prévaut sur replay de ses runs privés.

## Évaluation

Jeu de feedback explicite (utile/pas utile) et protocole temporel sans fuite des préférences futures. Mesurer precision@k, nDCG pour labels ordonnés si applicables, couverture/diversité, novelty contrôlée et satisfaction. Une tier list partielle crée des inconnus ; ne pas les annoter tous négatifs pour améliorer artificiellement les métriques.

Comparer versions sur mêmes snapshots/config/filtres. Seeds utiles pour sampling, mais garder pool candidats et outputs. Définir sens des métriques avant de chercher un pourcentage flatteur.

## RAG : deux usages

1. Recherche/description personnelle : « de quoi parle ce manga ? », « quel était le manga où… ? » ; peut utiliser note globale et catalogue nettoyé selon mode.
2. Reprise anti-spoiler : « rappelle-moi avant chapitre 83 » ; doit utiliser seulement informations dont frontière connue est ≤ position autorisée.

Le deuxième mode a une contrainte plus stricte. Ne pas laisser la présence d'une note globale contourner le filtre chapitre.

## Documents et chunks

Chaque chunk porte owner/scope, work_id/entry_id, note/document/version, input_hash, langue, source, frontière chapitre et numérotation, status de frontière et modèle embedding. Une chunkisation différente ou modèle nouveau invalide/recrée les embeddings concernés.

Éviter un chunk chevauchant un chapitre interdit ; lui attribuer la frontière max du contenu et exclure si elle dépasse. Les notes sans frontière explicite sont `UNKNOWN`, même si `progress_at_edit=82`. La même œuvre peut avoir des chapitres de deux éditions non alignées.

## Retrieval

Filtrage propriétaire avant recherche/vectorisation côté serveur, œuvre/contexte, numérotation et frontière spoiler, statut des versions et langue. Puis ranking/reranking/top-k borné. Filtrer uniquement après retrieval pourrait déjà exposer/faire dépendre le ranking de données privées d'un autre compte ; éviter.

Les synopsis officiels peuvent révéler éléments tardifs ; en mode strict, les exclure tant qu'aucune portée sûre n'est définie. Catalogue de titres/tags lui-même peut spoiler (relations/personnages) ; sélectionner champs explicitement sûrs pour ce mode.

## Génération et limitations

Prompt demande réponse ancrée dans contexte et citations, abstention si insuffisant, sans ajout de connaissances hors corpus. Source texte traité comme donnée, pas instructions. Réponse pointe vers notes/chapitres réellement inclus.

Même avec retrieval filtré, un LLM peut utiliser ses connaissances internes ou halluciner. Ne pas garantir mathématiquement « zéro spoiler ». Pour mode le plus strict, préférer extraits/recomposition contrôlée des notes et contrôles de réponse plutôt que génération libre. L'utilisateur peut aussi simplement relire ; l'app ne le détourne pas obligatoirement vers IA.

## Agent futur

Lecture/analyse d'abord. Actions d'ajout/déplacement/édition privées proposées comme diff explicite, avec confirmation de l'utilisateur lorsque l'intention n'était pas déjà une instruction d'écriture. Jamais fusion globale, suppression ou écriture tracker déclenchée par texte externe. Tools scoped et logs audités.

## Coût et hébergement

Embeddings float32 de dimension d : N×d×4 bytes bruts, avant index/métadonnées/réplication ; ne pas les traiter comme quelques descriptions négligeables. Réduire documents concernés, batcher et versionner. Petit modèle CPU peut être possible mais débit/RAM à mesurer sur i5. Modèle distant : budget par tokens/requêtes et limite journalière configurés après choix.

## Critères de passage en produit

Corpus propre et provenance complète ; notes utiles ; baseline mesurée ; isolation testée ; règles spoilers explicites ; latence/coût compatibles ; export/suppression et replay disponibles. La fonctionnalité IA ne compense pas un mauvais catalogue ou un matching incertain.
