# Modèle de données

## Statut et conventions

Schéma conceptuel détaillé, à traduire en migrations après validation de la stack. Les tables futures sont signalées ; il n'est pas nécessaire de créer toutes les tables de RAG au premier jour.

IDs internes : UUID ; séquences/révisions : bigint sérialisé en chaîne JSON pour éviter les conversions numériques imprécises. Horodatages : UTC, PostgreSQL `timestamptz`. Chapitres : `numeric(12,3)` proposé, API décimale en chaîne ; précision à confirmer Q06. Rang de listes initial : entier avec réordonnancement transactionnel ; fractional indexing différé.

`created_at`, `updated_at` et `deleted_at` ne remplacent pas les révisions ou la provenance. Les colonnes essentielles aux filtres/contraintes restent relationnelles. JSONB sert aux payloads versionnés et paramètres variables, pas à dissimuler toutes les relations.

## Relations principales

```mermaid
erDiagram
  USER ||--o{ LIBRARY_ENTRY : possede
  WORK ||--o{ LIBRARY_ENTRY : reference
  WORK ||--o{ SOURCE_WORK : rapproche
  SOURCE ||--o{ SOURCE_WORK : identifie
  SOURCE_WORK ||--o{ RAW_RECORD : observe
  RAW_RECORD ||--o{ PROCESS_INPUT : alimente
  PROCESS_RUN ||--o{ PROCESS_INPUT : utilise
  PROCESS_RUN ||--o{ PROCESSED_RECORD : produit
  WORK ||--o{ METADATA_SELECTION : affiche
```

Une entrée provisoire a `work_id = NULL` et garde un titre privé. Elle ne crée pas une œuvre canonique douteuse. Des clés composites ou checks de propriétaire complètent les relations personnelles.

## Identité et appareils — MVP

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `app_user` | id, email_normalized, password_hash ou identité externe, created_at, disabled_at | Email unique si auth email choisie |
| `device` | id, user_id, name, platform, last_seen_at, last_device_seq, revoked_at | UUID stable par installation, propriétaire immuable |
| `auth_session` | id, user_id, device_id, refresh_token_hash, family_id, expires_at, revoked_at | Token hash unique ; index expiration |
| `user_sync_state` | user_id, next_revision, minimum_available_revision | Une ligne par utilisateur ; verrou pour ordre de commits |

La session n'est pas un RAW. Token fournisseur chiffré, token refresh de l'application stocké hashé. Les clés de chiffrement restent hors DB.

## Catalogue canonique — MVP progressif

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `work` | id, main_title, type, publication_status, original_language, origin_country, start_year, canonical_revision, metadata_state, created_at, redirect_work_id nullable | type non nul/check enum ; redirect différent de soi et sans cycle |
| `work_title` | id, work_id, title, normalized_title, language, kind, source_work_id nullable, raw_record_id nullable, normalizer_version | Index normalisé, work_id ; unicité work/title/langue/kind avec NULLs gérés |
| `source` | id, key, name, base_url, capabilities_version, enabled, terms_checked_at | key unique ; capacités déclarées hors secrets |
| `source_work` | id, source_id, external_id, work_id nullable, url, last_checked_at, latest_raw_record_id, linkage_state | UNIQUE(source_id, external_id) ; index work_id |
| `author` | id, display_name, normalized_name | Homonymes autorisés ; pas unique sur nom |
| `work_author` | work_id, author_id, role, source_work_id nullable | Unicité relation avec rôle ; provenance |
| `tag` | id, name, normalized_name, kind, taxonomy_version | kind GENRE/TAG ; mapping sources séparé |
| `work_tag` | work_id, tag_id, source_work_id nullable, evidence_record_id nullable | Index par tag et œuvre |
| `tag_mapping` | source_id, external_tag_key, tag_id, mapping_version | Mapping explicable/versionné |
| `work_relation` | id, from_work_id, to_work_id, relation_type, evidence_id nullable | Interdire auto-relation ; pas de fusion implicite |

`kind` de titre proposé : `PRIMARY`, `ORIGINAL`, `ROMAJI`, `TRANSLATED`, `ALTERNATIVE`. Une langue peut être inconnue ; pas de faux code `en` par défaut. Une preuve issue d'une saisie manuelle utilise un audit explicite, pas un faux raw fournisseur.

## Observations, descriptions et covers

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `metadata_candidate` | id, work_id, field_name, language nullable, value_json, source_work_id nullable, raw_record_id nullable, processed_record_id nullable, field_hash, quality_components, observed_at | Au moins une provenance identifiable ou audit manuel |
| `work_description` | id, work_id, language nullable, text, raw_record_id nullable, processed_record_id nullable, origin_kind, content_hash, version | Index work/langue ; original et clean distincts |
| `work_cover` | id, work_id, source_work_id, external_url, external_cover_id nullable, volume_label nullable, language nullable, discovered_at, last_checked_at, content_hash nullable, status | URL/métadonnées ; pas de BLOB image par défaut |
| `metadata_selection` | id, work_id, field_name, language nullable, candidate_id, selection_rule_version, reason_json, selected_at, replaced_selection_id nullable | Historique append-only ; index œuvre/champ/date |
| `current_metadata_selection` | work_id, field_name, language_key, selection_id | Une sélection active par champ/langue ; language_key normalisé |
| `work_refresh_state` | work_id, source_id, field_group, last_success_at, last_changed_at, next_due_at, failure_count, active_job_id nullable | Unicité œuvre/source/groupe |

La projection `work.main_title` est une valeur pratique issue d'une sélection ou d'une saisie auditée. La description courante suit une sélection ; ne pas mettre deux autorités concurrentes. `is_primary` de cover peut être exposé en API depuis la sélection active ; s'il est matérialisé, garantir l'unicité et la cohérence transactionnelle.

Plusieurs descriptions par langue/source sont conservées sans concaténation automatique. Les couvertures de volumes différents sont légitimes ; deux URL différentes peuvent désigner le même fichier et une URL stable peut changer de contenu.

## Données brutes et runs — socle dès ingestion

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `raw_record` | id, source_work_id, source_endpoint_key, payload_schema_version, raw_payload_bytes ou ref blob, raw_hash, semantic_hash nullable, fetched_at, provider_updated_at nullable, media_type | Immuable ; hash SHA-256 des octets archivés ; pas de secrets |
| `fetch_observation` | id, source_work_id, raw_record_id nullable, checked_at, http_status, provider_revision nullable, etag nullable, error_code nullable | Chaque vérification utile ; index source/date |
| `raw_field_hash` | raw_record_id, field_path, extraction_version, field_hash | Unicité champ/version ; invalide seulement la transformation concernée |
| `pipeline_definition` | id, name, version, code_commit, config_hash, manifest_ref, determinism_level, input_schema_version, output_schema_version | UNIQUE(name, version, config_hash) avec version immutable |
| `process_run` | id, job_id, attempt_id, worker_id, pipeline_definition_id, started_at, finished_at, status, environment_json, parameters_json, seed nullable, model_manifest nullable, prompt_hash nullable, error_code nullable | Un run par essai identifié ; pas unique sur input seul |
| `process_input` | run_id, input_kind, input_ref, input_hash, input_order | Plusieurs entrées possibles ; ordre explicite |
| `processed_record` | id, run_id, output_kind, output_schema_version, output_json ou blob_ref, output_hash, validation_state | Sortie originale immuable ; peut être rejetée |
| `processing_artifact` | id, run_id, kind, file_hash, blob_ref, size_bytes, media_type | Manifest/config/prompt complet ou référence immuable |

Pour déduplication RAW : conserver un snapshot par contenu inchangé dans le périmètre source/external ID et rattacher les nouvelles observations. Un retour futur au contenu ancien peut réutiliser le snapshot mais crée une nouvelle observation. L'historique d'observations préserve la chronologie.

Le code original et les poids de modèle ne vivent pas nécessairement en PostgreSQL ; un commit seul n'est reproductible que si le dépôt/artefact reste récupérable. Références immuables et hashes vérifiés dans un stockage durable.

## Bibliothèque et progression — MVP

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `library_entry` | id, user_id, work_id nullable, provisional_title nullable, reading_status, progress_value nullable, progress_label nullable, numbering_scope, initialized_at nullable, initialization_group_id nullable, revision, last_operation_id, added_at, updated_at, deleted_at nullable | UNIQUE(user_id, work_id) pour entrées actives non-null ; entrée provisoire avec titre requis |
| `library_initialization` | id, user_id, state, policy_version, started_at, finalized_at | Groupe explicitement fermé |
| `progress_candidate` | id, entry_id, initialization_group_id nullable, origin_kind, origin_ref, value, numbering_scope, source_modified_at nullable, observed_at | Trace des valeurs initiales ; pas de MAX inter-scope |
| `progress_history` | id, user_id, entry_id, operation_id, old_value, new_value, old_status, new_status, revision, origin, source_modified_at nullable, accepted_at, decision_reason | Append-only sous rétention privée |
| `sync_operation` | user_id, operation_id, device_id nullable, device_seq nullable, payload_hash, result_json, received_at | UNIQUE(user_id, operation_id) ; répétition payload différent interdite |
| `user_change` | user_id, revision, entity_type, entity_id, entity_revision, change_kind, payload_schema_version, payload_json, committed_at | PK(user_id, revision) ; écrit sous verrou user_sync_state |
| `sync_conflict` | id, user_id, entity_type, entity_id, base_revision, candidate_operations_json, reason, resolution_operation_id nullable, created_at, resolved_at | Index propriétaire/non-résolu |

Une suppression conserve une tombstone pendant la fenêtre de compatibilité offline. `UNIQUE(user_id, work_id)` actif ne fusionne pas automatiquement les notes d'anciennes entrées supprimées. Le merge applique les règles explicites dans `MATCHING.md`.

## Trackers et imports — MVP élargi

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `tracker_account` | id, user_id, source_id, external_user_id, encrypted_credentials, key_version, enabled_directions, scopes, last_sync_at, revoked_at | UNIQUE utilisateur/source/compte externe selon politique Q08 |
| `tracker_binding` | id, tracker_account_id, entry_id, source_work_id, numbering_mapping_version nullable, last_seen_remote_revision nullable, last_seen_remote_hash, last_exported_hash, last_exported_operation_id nullable | Propriétaires cohérents ; unique binding |
| `tracker_sync_run` | id, account_id, direction, state, cursor, counters_json, started_at, finished_at, error_code | Pas de secret dans counters |
| `import_batch` | id, user_id, file_hash, schema_version, mapping_json, mode, initialization_group_id nullable, state, total_rows, counters_json, created_at | Réutilisation même import par clé/idempotence, pas interdiction de tout réimport |
| `import_row` | id, batch_id, row_number, original_values_json, normalized_values_json, state, error_codes, entry_id nullable, match_decision_id nullable | UNIQUE(batch_id, row_number) ; index batch/état |
| `match_decision` | id, input_kind, input_id, candidate_work_id nullable, algorithm_version, run_id nullable, features_json, weights_json, score nullable, calibrated_probability nullable, state, reason_codes, actor_kind, actor_id nullable, created_at, superseded_by nullable | Score ≠ probabilité ; index cas à revoir |
| `work_merge_audit` | id, from_work_id, to_work_id, evidence_json, actor, migration_map_json, created_at, reversed_by nullable | Historique des déplacements d'associations |

Les données d'import privées ne doivent pas devenir des RAW de catalogue partagé par défaut. Une requête d'extraction fournisseur peut créer un RAW public séparé.

## Queue et workers — MVP pipeline

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `worker_identity` | id, credential_hash, capabilities_json, handler_versions_json, limits_json, last_seen_at, revoked_at | Credential dédié ; pas de secrets d'utilisateur |
| `job` | id, kind, payload_schema_version, payload_json, calculation_key, priority, state, available_at, attempt_count, max_attempts, lease_generation, lease_owner_id nullable, lease_expires_at nullable, created_at, accepted_output_id nullable | UNIQUE(calculation_key) pour même calcul/politique ; index state/available_at/priority |
| `job_attempt` | id, job_id, generation, worker_id, started_at, heartbeat_at, ended_at, state, run_id nullable, failure_code nullable | UNIQUE(job_id,generation) ; fencing |
| `job_result_receipt` | job_id, submission_id, attempt_id, payload_hash, response_json, accepted_at | Dédup soumission ; ancien lease rejeté |

`calculation_key` comprend hash d'entrées ordonnées, pipeline/version, config, modèles/prompts/seed et schémas pertinents. Une nouvelle demande volontaire d'expérimentation ajoute un `experiment_id` ; ne pas supprimer une sortie antérieure.

## Notes et préférences — futur

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `user_note` | id, user_id, entry_id, kind GLOBAL/POSITION/RANGE, title nullable, content, chapter_start nullable, chapter_end nullable, numbering_scope nullable, spoiler_through nullable, spoiler_scope_state, revision, created_at, updated_at, deleted_at | Une globale active par entrée proposée ; plage cohérente |
| `user_note_revision` | note_id, revision, content, spoiler_scope, operation_id, edited_at, progress_at_edit nullable | Variantes concurrentes conservées |
| `user_list` | id, user_id, name, list_type RANKED/TIERED, context_json, capacity nullable, revision, deleted_at | Capacity positive si définie |
| `user_tier` | id, user_id, list_id, name, color nullable, position, revision, deleted_at | Propriétaire/list cohérents ; position unique active |
| `user_list_item` | id, user_id, list_id, entry_id, tier_id nullable, position, revision, deleted_at | Une entrée active par liste ; tier de la même liste ; rang unique dans conteneur |
| `user_tag` / `entry_user_tag` | propriétaire, label, relation entrée | Tags privés distincts des tags canoniques |

Un tier appartient à une liste, pas uniquement à un utilisateur : plusieurs tier lists peuvent avoir des catégories différentes. Les tops réutilisent `user_list` sans tiers ; pas deux systèmes incohérents de ranking.

## Recommandations et RAG — futur conditionnel

`dataset_snapshot` : manifest, références exactes/révisions, hash et filtres. `recommendation_run` : user_id, algorithme, snapshot, config, seed, résultats ordonnés, métriques. `recommendation_reason` : facteurs réellement calculés et limitations. `embedding_record` : propriétaire/périmètre, document/version/hash, modèle/hash, dimension, vecteur ou référence, validité. `rag_run` : user_id, question, retrieval_config, références/révisions de chunks, frontière de spoilers, prompt/modèle/paramètres, réponse et contrôles.

N'ajouter ni extension vectorielle ni tous ces modèles avant d'avoir choisi la stratégie et mesuré stockage/mémoire. Le coût des embeddings n'est pas négligeable comme celui de quelques textes.

## Schéma SQLite client

| Table locale | Contenu |
| --- | --- |
| `local_profile` | Compte actif, device_id, version schema |
| `work_cache`, `title_cache`, `tag_cache`, `cover_cache_meta` | Projection utile des œuvres consultées/possédées |
| `local_library_entry` | État affiché et dernière projection serveur connue |
| `local_note`, `local_list`, `local_tier`, `local_list_item` | Objets privés futurs |
| `outbox_operation` | UUID, séquence appareil, base revision, payload, hash, essais, next_retry_at |
| `sync_checkpoint` | Curseur confirmé, snapshot bootstrap, minimum serveur |
| `local_conflict` | Variantes et action de résolution |
| `provisional_identity_map` | ID local → ID canonique/entrée serveur |
| `local_import_row` | Preview et travail offline d'un import |

Chaque opération locale modifie projection + outbox dans une transaction SQLite. À réception d'un état serveur, rejouer les opérations locales non acquittées sur la projection de base ; ne pas écraser la valeur optimiste affichée sans explication.

Pas de RAW complet ni de secrets serveur dans SQLite. Les sessions vont dans le stockage sécurisé plateforme. FTS locale est un choix à prototyper ; index SQL normalisés minimum.

## Index et performances

Priorités : `library_entry(user_id, reading_status, updated_at, id)`, titres normalisés, IDs externes uniques, change feed par user/révision, jobs éligibles, lignes import par batch/état, notes/listes par propriétaire. Pour la recherche floue serveur, index adaptés à décider après EXPLAIN et benchmark ; ne pas installer une extension pour chaque idée.

Les contraintes d'unicité avec valeurs NULL demandent une stratégie explicite (index partiels, normalisation ou syntaxe appropriée à version DB). Tester les migrations sur DB réelle. Éviter N+1, paginer les historiques et ne pas indexer inutilement tous les payloads JSON.

## Rétention et taille

Mesurer données, index, WAL, backups et cache séparément. 100 000 œuvres × 3 textes × 1 Ko ≈ 300 Mo de texte brut décimal ; ce n'est pas la taille réelle PostgreSQL. 100 000 œuvres × 3 covers × 200 Ko ≈ 60 Go de fichiers, hors réplication/cache. Historique, JSON, embeddings et index peuvent multiplier le stockage.

Compacter observations répétitives selon politique sans casser la provenance retenue. La suppression de compte efface données privées, notes, runs privés et embeddings associés, tout en laissant le catalogue partagé légalement conservable. Les backups suivent leur propre cycle d'expiration.

## Première implémentation locale — 20 octobre 2026

Le schéma SQLite v1 réellement exécuté est dans `apps/client/lib/library/library_repository.dart`, au sein du dépôt parent. Il contient local_profile, local_library_entry et outbox_operation uniquement ; les autres tables ci-dessus restent conceptuelles. Voir ADR-019 et LOCAL_LIBRARY pour la précision exacte, les transactions, les révisions locales et le journal avant raccordement au serveur.

## Extension anime à concevoir — ADR-024 — après le MVP

Fonctionnalité différée : les indications suivantes concernent uniquement une évolution après le MVP. Aucun ajout de type, unité, migration ou contrat anime n’est requis pour livrer le MVP manga.

Le modèle conceptuel doit inclure ANIME et une unité de progression explicite ; le schéma réel SQLite v1 ne les supporte pas. Les identités externes incluent le média/espace source (un ID MAL anime n’est pas un ID MAL manga). Avant migration, définir épisode/chapitre/volume, préserver la progression manga en millièmes et l’outbox, puis tester migration et compatibilité des payloads versionnés. Les anciennes colonnes de progression ci-dessus ne constituent pas encore un contrat anime.

## Premier socle PostgreSQL livré — ADR-025

Migration embarquée `backend/src/Api/Persistence/Migrations/001_identity.sql` dans le dépôt parent : app_user, device, auth_session, auth_refresh_token, google_challenge et user_sync_state. Reçus de refresh consommés conservés pour détecter les réutilisations ; sessions révoquées consultées à chaque requête authentifiée. Les jetons restent hashés ; aucun contenu de bibliothèque serveur n’est encore stocké.

Les clés et champs ci-dessus restent des cibles conceptuelles : le schéma réel utilise notamment device(user_id,id), auth_session.access_hash et une table séparée auth_refresh_token. L’identité appareil est isolée par compte. Le change feed, les projections library/history et les snapshots ne sont pas créés. Migrations explicites, transactionnelles et à checksum ; la base de tests est jetable. Voir backend/README.md pour commandes et limites.
