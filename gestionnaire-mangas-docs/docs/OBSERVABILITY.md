# Mesures, audit et explication des résultats

## Question centrale

Pour chaque résultat : quelle entrée, quelle source, quelle version, quelle règle, quels paramètres et quelle sortie ? Pour chaque problème : où le temps et la mémoire sont consommés, quelle opération a été appliquée, quel job a été repris et quelles données sont réellement perdues ou seulement en attente ?

## Trois couches à distinguer

Logs opérationnels : panne/latence/transport, rétention courte. Audit métier : modification, matching, sélection, merge et résolution. Provenance de calcul : inputs/config/modèle/prompt/seed/outputs, nécessaire au replay. Garder tous les logs n'est ni une stratégie de provenance ni une bonne gestion de stockage.

## Corrélation

`request_id` → `operation_id` ou `import_id` → `job_id` → `attempt_id` → `run_id` → `raw_record_id` / `processed_record_id` → `selection_id`. Pour privé : user_id protégé. Conserver les liens en DB/manifests ; ne pas faire dépendre une explication uniquement d'un log qui expire demain.

## Logs structurés

timestamp UTC, severity, component, event_name, version, request/job/run IDs, duration, result/error_code. Pas de contenu note/token par défaut. Redacter erreurs HTTP externes avant logging. Rotation taille/date ; exporter hors hôte si besoin sans ajouter de lourde stack.

## Métriques

| Domaine | Mesures |
| --- | --- |
| UI/client | Temps première page, latence recherche, outbox age/count, erreurs SQLite, cache bytes |
| API | Count/erreurs/latence par route, taille batch, auth failures |
| DB | Connexions, requêtes lentes, locks, table/index/WAL size, espace libre |
| Sync | APPLIED/DUPLICATE/CONFLICT/REJECTED, cursor expired, opérations pending |
| Imports | Lignes par état, temps/phase, débit, reprise et mémoire |
| Matching | Auto/revue/unmatched, précision échantillon, erreurs de fusion |
| Sources | Last success, requests, 401/429, quota, unchanged vs changed, freshness |
| Jobs | Queue depth/age, wait/run time, retries, lease expirés, dead-letter |
| Workers | Last seen, capabilities, CPU/RSS, inputs/outputs bytes, runs acceptés |
| Pipeline | Qualité composants, output rejeté, changement sélection, cache/dedup |
| Reco/RAG futur | Snapshot/versions, métriques ranking, couverture, coût, chunks exclus, abstention |

Limiter cardinalité métrique : pas un label Prometheus par work_id/user_id/run_id. Détails individuels dans audit/logs protégés. Un score n'est pas une métrique de qualité si aucun ground truth n'existe.

## Diagnostics utilisateur

Écran sync montrant dernier succès/erreur, pending, conflits et source déconnectée. Vue provenance avancée : source, récupéré le, pipeline/config, texte original/nettoyé si autorisé, sélection et motif. Bilan worker propre sans exposer credentials.

Paquet diagnostic facultatif : versions, IDs, erreurs, configuration redactée, compteurs et hashes. Pas de notes privées complètes automatiquement. L'utilisateur peut comprendre un problème sans apprendre les détails de queue quotidienne.

## Mesurer la bibliothèque

Compteurs exacts d'entrées actives, provisoires, types, états, classées/non classées et listes. Comptage des chapitres lus avec limites : position courante ne représente pas toujours total réel lu, à cause relecture, sauts et numérotations. Historique permet d'expliquer évolution, pas d'affirmer des heures de lecture inexistantes.

Top/rangs : contexte et date/version. Pas de moyenne arbitraire de tiers nommés. Pour volumes/temps de lecture estimés, afficher méthode et inconnus plutôt qu'une statistique « exacte ».

## Replay

Depuis une sélection : retrouver run, inputs et manifest ; vérifier artefacts/hashes ; recréer environnement compatible ; exécuter sans publication automatique ; comparer outputs exacts ou selon tolérance déclarée. Conserver nouveau run et diff. Pour LLM non replayable, montrer output original et contexte ; ne pas appeler une différence un bug si le niveau TRACE_ONLY était annoncé.

## Expérimentation

Baseline et nouvelle version sur même snapshot, mêmes filtres et protocole. Résultat avec seed quand utile, machine, config, tailles, latence, mémoire et qualité. Distinguer amélioration de précision, de débit et réduction revue ; pas un unique score masquant les régressions.

## Alertes proposées

Backup > 24 h/échec, espace disque bas, OOM, absence worker avec queue haute priorité vieillissante, hausse conflits inattendue, 429 prolongés, pipeline rejets inhabituels et hausse mauvaises associations. Seuils à configurer selon usage ; les chiffres de prototype ne sont pas des SLA définitifs.
