# Contrats API cibles

## Statut

Spécification cible, dont les tranches identité et synchronisation privée sont implémentées : health checks, capabilities, register/login/refresh/logout, Google challenge/login, me et appareils (liste/révocation). Le contrat livré est `contracts/openapi.json` dans le dépôt parent ; les routes non présentes dans ce contrat restent futures. Préfixe /v1 pour les routes métier ; /health reste à la racine. Register e-mail est limité au développement ; Google réel n’est pas testé. Voir backend/README.md. Les chemins ci-dessous appartiennent à notre API, pas aux fournisseurs. Les endpoints futurs notes/listes/assistant ne sont pas obligatoires au MVP. Le premier schéma SET_PROGRESS est dans contracts/sync-push-v1.schema.json ; push/pull, instantanés et historique sont livrés côté serveur (ADR-026).

## Conventions

- Préfixe `/v1` ; transport HTTPS hors développement local.
- JSON UTF-8, clés `snake_case`, UUID internes, chapitre/révision/seq en chaînes.
- Dates ISO 8601 UTC ; enums stables en majuscules.
- Auth `Authorization: Bearer ...` pour clients ; credentials worker distincts avec scopes.
- Propriétaire obtenu de la session, jamais pris comme autorité dans le body.
- `Idempotency-Key` pour créations HTTP ; `operation_id` stable pour sync. Conserver hash canonique du payload ; même clé avec body différent → 409.
- Pagination cursor, `limit` initial 50/max 200 pour listes ordinaires. Limites de push/import distinctes et configurées.
- `request_id` dans logs et réponse ; aucun token dans URL.
- Les updates directes vérifient `expected_revision` ; la sync porte `base_revision` et sa politique métier.

Une version de ressource et un curseur opaque ne se mélangent pas. Une fiche peut exposer un ETag, mais celui-ci ne remplace pas le journal de synchronisation.

## Erreur commune

```json
{
  "error": {
    "code": "REVISION_CONFLICT",
    "message": "Cette donnée a été modifiée sur un autre appareil.",
    "request_id": "req-example",
    "details": {"entity_id": "entry-example", "current_revision": "118"},
    "retryable": false
  }
}
```

Les valeurs `*-example` illustrent des références, pas des UUID valides. Les fixtures de contrat fourniront des UUID valides et hashes SHA-256 complets.

| HTTP | Codes typiques | Effet client |
| --- | --- | --- |
| 400 | `INVALID_REQUEST`, `UNSUPPORTED_SCHEMA` | Corriger, pas de retry aveugle |
| 401 | `AUTH_REQUIRED`, `TOKEN_EXPIRED` | Refresh/reconnexion |
| 403 | `SCOPE_DENIED`, `WORKER_REVOKED` | Stop action concernée |
| 404 | `NOT_FOUND` | Ne pas révéler une ressource d'un autre compte |
| 409 | `REVISION_CONFLICT`, `IDEMPOTENCY_MISMATCH`, `STALE_LEASE` | Préserver variantes ou reprendre job |
| 410 | `CURSOR_EXPIRED`, `SNAPSHOT_EXPIRED` | Bootstrap sans effacer outbox |
| 413 | `PAYLOAD_TOO_LARGE` | Réduire batch ou fichier |
| 422 | `INVALID_PROGRESS`, `INCOMPARABLE_NUMBERING`, `INVALID_RANGE` | Expliquer le champ |
| 429 | `RATE_LIMITED` | Attendre `Retry-After` |
| 503 | `TEMPORARILY_UNAVAILABLE` | Retry borné avec backoff |

## Identité

| Méthode / chemin | Entrée et sortie | Notes |
| --- | --- | --- |
| POST `/auth/register` | E-mail/mot de passe/appareil → 202 générique, puis preuve et login séparé | Envoi activé requis, sauf raccourci Development |
| POST `/auth/login` | Credentials → access token, refresh token, expires_in | Rate limit et erreurs non énumérantes |
| POST `/auth/refresh` | refresh_token → paire renouvelée | Rotation et détection de réutilisation |
| POST `/auth/logout` | session courante | Révocation |
| GET `/me` | id, préférences, sync compatibility | Jamais password_hash |
| POST `/devices` | nom, platform → device_id | Futur : actuellement enregistré lors de login avec device_id client |
| GET `/devices` | appareils propres | Pagination |
| DELETE `/devices/{id}` | révocation appareil | Ne supprime pas bibliothèque |
| POST `/account/exports` | format → job privé | Export complet |
| DELETE `/account` | confirmation/session récente selon Q05 | Suppression privée contrôlée |

Actions livrées : POST `/auth/email/confirmation-request`, `/auth/email/confirm`, `/auth/password/reset-request`, `/auth/password/reset`. Demande par adresse → 202 générique ; preuve par adresse, code de six chiffres et nouveau mot de passe → 204 sans session. Expiration dix minutes, cinq essais ; quotas et transports dans [EMAIL_ACCOUNTS](EMAIL_ACCOUNTS.md). SMTP/Mailpit et API Resend configurables ; réception fournisseur réelle non testée. Le contrat exécutable est `contracts/openapi.json`.

## Catalogue

| Méthode / chemin | Contrat |
| --- | --- |
| GET `/works` | `q`, `type`, `genre`, `tag`, `language`, `cursor`, `limit`; résultats + next_cursor |
| GET `/works/{id}` | Projection canonique, sélection/provenance résumée, fraîcheur |
| GET `/works/{id}/titles` | Titres alternatifs et origine |
| GET `/works/{id}/descriptions` | Variantes langue/source, qualité, sélection |
| GET `/works/{id}/covers` | URL/métadonnées disponibles |
| GET `/works/{id}/provenance` | Chaîne des sélections/traitements, vue limitée sans secrets |
| POST `/works/{id}/refresh` | Groupes, sources optionnelles → 202 job ou job existant |
| GET `/jobs/{id}` | État autorisé et progression, sans payload technique privé |

Pas de endpoint USER libre pour modifier tout le catalogue global. Une correction personnelle/proposition est une action auditée qui ne devient canonique qu'après validation selon le protocole retenu.

Exemple refresh :

```json
{
  "field_groups": ["METADATA", "DESCRIPTIONS", "COVERS"],
  "priority_reason": "USER_REQUEST"
}
```

Réponse 202 : `job_id`, `state`, `reused_existing_job`, `last_checked_at`. La priorité finale est bornée serveur, pas choisie arbitrairement par le client. `429` peut différer la demande ; pas de promesse de quota contourné.

## Bibliothèque

| Méthode / chemin | Contrat |
| --- | --- |
| GET `/library` | Filtres état/type/recherche, cursor ; projections privées |
| POST `/library/entries` | work_id ou provisional_title ; progression initiale comparable ; operation_id |
| GET `/library/entries/{id}` | État personnel + référence catalogue + revision |
| PATCH `/library/entries/{id}` | Champs modifiés, expected_revision, operation_id |
| DELETE `/library/entries/{id}` | Tombstone avec expected_revision et operation_id |
| POST `/library/entries/{id}/restore` | Restauration explicite |
| GET `/library/entries/{id}/history` | Changements de progression et motifs, paginés |

Les clients offline emploient de préférence le push unifié ; ces endpoints directs réutilisent les mêmes services et mécanismes d'idempotence, pas un deuxième moteur de règles.

Projection personnelle :

```json
{
  "id": "entry-example",
  "work_id": "work-example",
  "reading_status": "READING",
  "progress": {"value": "73.5", "label": null, "numbering_scope": "default"},
  "revision": "117",
  "initialized_at": "2026-10-07T20:00:00Z",
  "deleted_at": null
}
```

`work_id` peut être null pour une entrée provisoire, avec `provisional_title` non vide. Une diminution de progression valide n'est pas rejetée au motif qu'elle est inférieure.

## Push/pull

POST `/sync/push` : batch initial max 100, version et device connus.

```json
{
  "device_id": "device-example",
  "schema_version": 1,
  "operations": [{
    "operation_id": "operation-example",
    "device_seq": "42",
    "entity_type": "LIBRARY_ENTRY",
    "entity_id": "entry-example",
    "action": "SET_PROGRESS",
    "base_revision": "117",
    "client_modified_at": "2026-10-07T20:05:00Z",
    "payload": {"value": "20", "label": null, "numbering_scope": "default"}
  }]
}
```

Réponse : `results[]` avec `operation_id`, `status`, `entity_revision`, `conflict_id`/error éventuel et projection acceptée. Une réponse HTTP 200 peut contenir des conflits par opération ; le client ne suppose pas que tous les éléments sont appliqués.

GET `/sync/pull?cursor=opaque&limit=200` : `events[]`, `next_cursor`, `has_more`, `minimum_available_revision`. Chaque event : entity_type/id, revision, kind UPSERT/DELETE/REDIRECT, payload versionné. `next_cursor` correspond seulement à la plage sûre effectivement retournée.

POST `/sync/snapshots` → 202 ou snapshot prêt : `snapshot_id`, `revision`, `expires_at`. GET `/sync/snapshots/{id}/pages?cursor=...` → projections de ce snapshot. GET `/sync/conflicts` et POST `/sync/conflicts/{id}/resolve` → variante choisie ou valeur corrigée, nouvelle operation_id et base courante.

## Imports et matching

| Méthode / chemin | Contrat |
| --- | --- |
| POST `/imports` | Multipart CSV + mapping/mode/idempotence → import_id |
| GET `/imports/{id}` | Bilan de compteurs et phase |
| GET `/imports/{id}/preview` | Pages de lignes validées/erreurs avant commit |
| POST `/imports/{id}/confirm` | Mode, groupes init, mapping confirmé → traitement |
| POST `/imports/{id}/cancel` | Arrêt futur ; lignes déjà appliquées conservées et signalées |
| GET `/imports/{id}/rows` | États et raison par ligne, cursor |
| GET `/matching/reviews` | Cas du propriétaire uniquement |
| GET `/matching/reviews/{id}/candidates` | Candidats + caractéristiques + preuves |
| POST `/matching/reviews/{id}/resolve` | work_id choisi, création provisoire maintenue ou rejet |
| POST `/matching/reviews/{id}/reopen` | Corriger une association sans supprimer l'entrée |
| POST `/exports` | CSV bibliothèque ou format structuré → job privé |

La taille maximale de CSV est configurée et annoncée par `/capabilities`, proposition initiale 20 MiB. Les imports offline peuvent préparer et afficher les lignes localement ; l'association au catalogue se finalise en ligne.

## Trackers

GET `/tracker/providers` retourne capacités vérifiées. POST `/tracker/accounts/connect` initie le mécanisme autorisé du fournisseur. POST `/tracker/accounts/callback` traite un retour d'auth avec state et contrôle de redirect. Les paramètres exacts suivent l'adaptateur, sans généraliser OAuth à toutes les sources.

GET `/tracker/accounts`, DELETE `/tracker/accounts/{id}`, PATCH `/tracker/accounts/{id}/settings`, POST `/tracker/accounts/{id}/sync`, GET `/tracker/accounts/{id}/runs`. Configuration : directions, champs, politique numérotation et preview initiale. Ne jamais exposer les credentials stockés dans une réponse.

## Worker interne

Ces routes utilisent une identité machine dédiée et ne sont pas accessibles à un token USER ordinaire. `/internal` n'est pas une mesure de sécurité en soi.

| Méthode / chemin | Contrat |
| --- | --- |
| POST `/internal/workers/register` | identité provisionnée, version programme, handlers, ressources → worker_id/compatibilité |
| POST `/internal/jobs/claim` | worker_id, handlers/versions, capacité libre, max_jobs → leases ou 204 |
| GET `/internal/jobs/{id}/inputs` | tentative active et token lease ; entrées bornées et hashes |
| POST `/internal/jobs/{id}/heartbeat` | attempt_id, generation, progression → nouveau lease_expires_at |
| POST `/internal/jobs/{id}/results` | submission_id, tentative, résultats/manifests/hashes → reçu idempotent |
| POST `/internal/jobs/{id}/fail` | erreur structurée, retryable, diagnostic limité |
| POST `/internal/jobs/{id}/release` | abandon gracieux sans résultat, motif |
| GET `/internal/workers/{id}/summary` | Statistiques de session autorisées |

Claim est POST parce qu'il mute la file ; pas un GET `/next` cachant une réservation.

Lease exemple :

```json
{
  "job_id": "job-example",
  "kind": "CLEAN_DESCRIPTION",
  "payload_schema_version": 1,
  "attempt_id": "attempt-example",
  "lease_generation": "3",
  "lease_token": "opaque-secret-example",
  "lease_expires_at": "2026-10-07T20:10:00Z",
  "calculation_key": "sha256-example",
  "pipeline": {"name": "description-cleaner", "version": "1.0.0", "config_hash": "sha256-example"},
  "inputs": [{"raw_record_id": "raw-example", "input_hash": "sha256-example", "field": "description.en"}]
}
```

Résultat : `submission_id`, `attempt_id`, `lease_generation`, `lease_token`, `run_manifest`, `outputs[]` avec `input_refs`, `output_schema_version`, contenu et hash. L'API recalcule les hashes et valide schema/provenance. Elle n'accepte pas des références RAW étrangères au job ni une sortie d'un ancien lease.

Un résultat répété avec même submission_id/hash retourne le reçu initial ; payload différent → 409. Un nouveau replay expérimental utilise une nouvelle identité de run ; jamais overwrite silencieux.

## Notes/listes — futur

GET/POST `/library/entries/{id}/notes`, GET/PATCH/DELETE `/notes/{id}`, GET `/notes/{id}/revisions`. Payload : kind, title, content, chapter_start/end, numbering_scope, spoiler_through, spoiler_scope_state, expected_revision/operation_id.

GET/POST `/lists`, GET/PATCH/DELETE `/lists/{id}`, POST `/lists/{id}/tiers`, PATCH/DELETE `/tiers/{id}`, POST `/lists/{id}/items`, POST `/lists/{id}/items/{item_id}/move`, DELETE item. Move utilise tier cible et voisins before/after, pas une liste complète non bornée dans chaque drag/drop. Si capacity atteinte : erreur explicite ou remplacement demandé, jamais suppression automatique du dernier item.

## Recommandations/assistant — futur

POST `/recommendation-runs` avec contexte/filtres ; GET run et raisons. POST `/assistant/queries` avec œuvre/périmètre/mode anti-spoiler → run ; GET réponse et sources. Streaming facultatif, pas préalable au MVP.

Pas de paramètres utilisateur permettant de désactiver l'isolation ou d'injecter un user_id dans le retrieval. Les réponses indiquent snapshot, version, sources et limitations.

## Capabilities et compatibilité

GET `/capabilities` : versions supportées, limites batches/fichiers, connecteurs actifs et champs, version schema client requise. GET `/health/live` sans données privées ; GET `/health/ready` confirme la disponibilité minimale DB. Les endpoints d'exploitation détaillés sont protégés.

## Tests de contrat

Valider JSON Schema/OpenAPI, decimals/NULLs, ordre de feed, erreurs, pagination, isolation, idempotence et lease expiré. Aucun test ne doit appeler un fournisseur réel à chaque commit. Smoke tests fournisseurs séparés, limités et déclenchés volontairement.

## Évolution anime à spécifier — ADR-024 — après le MVP

Fonctionnalité différée : les indications suivantes concernent uniquement une évolution après le MVP. Aucun ajout de type, unité, migration ou contrat anime n’est requis pour livrer le MVP manga.

Les exemples existants décrivent le contrat manga proposé. Avant prise en charge anime, versionner le type/unité de progression dans fiches, imports, opérations et historique ; distinguer IDs MAL anime/manga et refuser les unités incompatibles. Aucun endpoint ni contrat anime implémenté à ce stade.
