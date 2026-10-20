# Déploiement, ressources et récupération

## Infrastructure logique

Production sur une machine, VM ou conteneur hébergé avec budget total 1 Go RAM/4 vCPU. Aucun fournisseur/domaine choisi. API, PostgreSQL, proxy/TLS et scheduler doivent partager ce budget. Worker externe disponible à la demande ; aucun SLA utilisateur ne dépend de sa présence permanente.

Si conteneurs, les limites mémoire portent sur les processus réels plus overhead hôte. Docker Compose peut servir de convention de déploiement, pas une obligation acceptée. Kubernetes ne fait pas partie du socle.

## Budget initial à tester

Répartition illustrative, non allocation garantie : OS/agent/proxy 180 MiB, API+scheduler 220 MiB, PostgreSQL 300 MiB, marge 250 MiB. Total 950 MiB ; vérifier la convention Go/GiB du fournisseur. Un dépassement ou OOM sous charge impose ajustement, pas une affirmation que ces chiffres suffisent.

Configurer PostgreSQL avec pool/connections faibles, buffers et mémoire par opération modestes ; plusieurs connexions avec `work_mem` consomment plus que sa valeur seule. API : pagination, streaming imports, cache borné, pas de stockage catalogue complet en mémoire. Scheduler : batches courts. Mesurer RSS/cgroup/hôte, pas uniquement heap du runtime.

4 vCPU ne signifient pas quatre cœurs dédiés ni débit GPU. Stockage disque et IOPS restent inconnus. Prévoir croissance DB, index, WAL, journaux et backups ; surveiller espace libre avant OOM/disque plein.

## Configuration

Secrets de prod injectés par environnement ou gestionnaire de secrets : DB, signing key, encryption key fournisseur, identités worker. `.env.example` documente noms/formats sans valeurs réelles. Séparer dev/test/prod et comptes fournisseurs de test.

Versions SDK/runtime/DB/images épinglées. Les migrations sont une étape contrôlée, pas exécutées simultanément par tous les processus au startup. Health liveness ≠ readiness ; une panne de source ou absence worker ne rend pas nécessairement l'API non prête.

## Déploiement initial

1. Préparer machine, accès d'exploitation, stockage et HTTPS.
2. Installer/provisionner DB privée et comptes minimaux.
3. Charger secrets ; vérifier configuration.
4. Sauvegarder si des données existent ; migrer avec logs.
5. Démarrer API/scheduler, vérifier ready et smoke tests.
6. Tester connexion, bibliothèque et sync avec comptes de test.
7. Publier clients/worker versionnés et compatibles.
8. Configurer backup externe/rotation et réaliser restore isolé.

Le code de déploiement/CI sera créé pendant OPS-002 ; aucun script inexistant n'est annoncé comme exécutable.

## Releases et rollback

Branches/reviews, CI, artefacts avec checksums, numéro de version, notes d'upgrade. Release GitHub possible une fois dépôt/pipeline choisis ; ne pas créer une release au cours d'une simple rédaction documentaire.

Évolutions DB : expand/backfill/contract. Ancien client offline conserve compatibilité ou reçoit action d'upgrade explicite. Rollback binaire ne garantit pas rollback migration ; restaurer données seulement avec plan de pertes et accord correspondant. Test préalable sur copie synthétique/anonymisée.

## Sauvegardes

Sauvegarde cohérente PostgreSQL, manifests/blobs utiles, config non secrète et procédure de récupération des clés. Exports de bibliothèque ne remplacent pas la sauvegarde serveur. Une copie sur le même disque n'est pas une protection contre perte de machine.

Proposition initiale à acter Q22 : backup quotidien chiffré externalisé ; rétention 7 journaliers + 4 hebdomadaires, ajustée au coût/usage. RPO initial proposé 24 h ; RTO initial proposé 4 h. Ce sont objectifs à valider, pas garanties atteintes. Pour meilleure récupération, étudier WAL/PITR avec ses coûts et procédures.

Sauvegarder les clés dans un canal sécurisé indépendant et contrôler qui peut déchiffrer. Faire un restore isolé avant exposition puis périodiquement/avant migrations majeures. Vérifier counts, FK, contraintes, notes privées, RAW/run/selection et jobs. Ne pas relancer automatiquement anciens jobs acceptés ni publier deux fois des exports lors du restore.

## Checkpoints locaux et PC worker

Les clients conservent leur outbox jusqu'aux accusés. Un backup serveur ne contient pas les opérations restées uniquement offline ; export/backup local distinct si besoin. Le worker peut perdre son cache sans perdre l'autorité serveur. Les checkpoints de traitements coûteux et modèles/config doivent rester récupérables ou recalculables.

## Incidents

| Symptôme | Diagnostic initial | Action proposée |
| --- | --- | --- |
| API OOM | RSS total, DB, batch, logs, dernier déploiement | Réduire concurrence/cache, corriger puis redémarrer contrôlé |
| Queue bloquée | workers compatibles/last_seen, leases, dead-letter | Reclaim leases expirés, vérifier handlers/version |
| Tracker 401 | credentials/revocation | Suspendre et demander reconnexion au propriétaire |
| Tracker 429 | headers/Retry-After/quota partagé | Backoff ; pas multi-workers pour contourner |
| Description erronée | selection→processed→run→RAW | Invalider sélection, corriger pipeline et backfill ciblé |
| Mauvais matching | preuves/versions/merge audit | Détacher/réassocier, préserver données privées |
| Sync incorrecte | operation_id, base_revision, feed, dates crédibles | Stop write source concernée, préserver variantes et rejouer |
| Disque presque plein | DB/index/WAL/cache/backup | Rotation politique, extension disque ; pas purge RAW au hasard |
| Certificat/URL image cassé | TLS/host/source/fraîcheur | Fallback et refresh, pas blocage bibliothèque |

## Rétention

Fixer par catégorie : logs courts, snapshots bootstrap expirables, sessions expirées, feed/tombstones assez longs pour appareils offline, RAW/outputs utiles, imports privés, vecteurs dérivés et backups. Aucune purge ne casse la chaîne d'un résultat actif sans archivage ou diagnostic explicite.

Après suppression utilisateur : pas de future récupération de ses données privées via historique/vecteurs/caches ; backups expirent selon politique et ne sont pas réexposés en usage courant. Le catalogue partagé ne contient pas ses notes.

## Alertes minimales

API/DB indisponibles, mémoire/disque bas, backup en échec ou ancien, queue prioritaire vieillissante, workers absents si backlog utile, augmentation erreurs sync, sélection/validation rejets inhabituels. Alertes et collecte doivent rester légères ; pas de grande stack monitoring consommant le budget entier.
