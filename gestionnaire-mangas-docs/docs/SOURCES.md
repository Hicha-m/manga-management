# Sources et limites de vérification

## Source des besoins

Discussion utilisateur fournie dans cette conversation : refresh manuel, notes globales/spécifiques, classement personnalisable, provenance RAW/processed/selected, hashes, seed/reproductibilité et worker portable autonome. Contexte antérieur retrouvé : Windows/Android, offline-first, 10 000 œuvres, rôle USER unique, R1/type unique, R2/MAX initial puis dernière modification, production 1 Go RAM/4 vCPU.

La stack Flutter/SQLite/ASP.NET Core/PostgreSQL a été explicitement confirmée par l’utilisateur le 20 octobre 2026 dans cette conversation (« je confirme »). Les versions et bibliothèques ne sont pas encore arrêtées. Aucune information des projets de candidatures/OBD/navigateur n'est importée comme décision de ce projet.

## Références techniques consultées le 7 octobre 2026

| Sujet | Référence officielle | Usage et limite |
| --- | --- | --- |
| AniList : rate limits | [Rate Limiting](https://docs.anilist.co/guide/rate-limiting) | Recherche officielle disponible ; quotas dynamiques à lire dans headers, pas chiffre fixe garanti |
| AniList : disponibilité | [Considerations](https://docs.anilist.co/guide/considerations) | Les conditions d'exploitation peuvent réduire/disabler accès ; backoff et fonctionnement local |
| AniList : authentification | [Authentication](https://docs.anilist.co/guide/auth/) | Référence pour futur adaptateur ; aucun token ou flow exécuté ici |
| AniList : liste/mutations | [Media List](https://docs.anilist.co/guide/graphql/queries/media-list), [Mutations](https://docs.anilist.co/guide/graphql/mutations) | Références repérées ; schéma précis à vérifier avant implementation |
| AniList : conditions | [Terms of Use](https://docs.anilist.co/guide/terms-of-use) | Accès direct 403 dans cette session ; ne pas prétendre validation de collecte exhaustive |
| MangaDex | [API docs](https://api.mangadex.org/docs), [Dépôt officiel de documentation](https://gitlab.com/mangadex-pub/mangadex-api-docs) | URL/dépôt repérés ; page API inaccessible lors contrôle ; capacités non validées ici |
| MangaUpdates | [API officielle](https://api.mangaupdates.com/) | Page inaccessible lors contrôle ; auth/quotas/endpoints et droits à vérifier |
| PostgreSQL queue | [SELECT et locking](https://www.postgresql.org/docs/current/sql-select.html) | Documentation ouverte ; SKIP LOCKED envisageable pour claim queue |
| SQLite transactions | [Transaction](https://www.sqlite.org/lang_transaction.html) | Documentation ouverte ; écriture transactionnelle locale, contention à gérer |
| ASP.NET Core scheduler | [Hosted services](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/host/hosted-services) | Documentation ouverte ; hôte léger possible, pas queue en RAM comme autorité |
| Flutter état UI | [Approaches to state management](https://docs.flutter.dev/data-and-backend/state-mgmt/options) | Documentation ouverte ; choix précis non imposé |

Ces références soutiennent des choix techniques généraux ; elles ne remplacent pas une vérification du schéma fournisseur au moment de coder. Aucun endpoint externe exact, quota MangaDex/MangaUpdates ou permission d'aspiration exhaustive n'est affirmé comme testé.

## Checklist par adaptateur

Noter date de vérification, docs/schema version ou hash, auth/scopes, pagination, IDs, champs de liste/progression, timestamp/revision de modification, labels de numérotation, rate limits/headers, 429/backoff et conditions de conservation/cache. Tester avec compte de test autorisé ; stocker fixtures redactées.

L'existence d'une API publique ne signifie pas autorisation de reconstruire un catalogue exhaustif ou concurrent. Identifier la portée autorisée avant un gros backfill ; le catalogue progressif peut commencer sur les œuvres réellement utilisées. Toute impossibilité devient une capacité d'adaptateur explicite, pas une implémentation contournant les restrictions.

## Valeurs illustratives

Tailles texte/covers sont calculs d'ordre de grandeur, pas mesures de catalogue réel. Quotas, TTL, seuils de matching, budgets processus, benchmarks et RPO/RTO proposés doivent être mesurés/actés. Les nombres de jobs réalisés cités dans la discussion étaient des exemples, pas des résultats de ce projet.

## Maintien

Actualiser ce fichier et l'adaptateur lorsque docs changent. Ne pas parcourir Internet pour remplacer les besoins utilisateur ; seuls contrats fournisseurs/versions externes exigent nouvelle vérification. Les liens source sont utiles à la revue mais les versions/manifests utilisés doivent aussi rester récupérables pour replay.

## SQLite client — 20 octobre 2026

[Package sqlite3](https://pub.dev/packages/sqlite3) et [code mainteneur](https://github.com/simolus3/sqlite3.dart) consultés pour le chargement natif multi-plateforme. Version réellement utilisée : 3.7.1, épinglée dans pubspec.yaml et pubspec.lock ; APIs vérifiées dans le package téléchargé et par tests sur de vrais fichiers SQLite. Voir ADR-019 pour les licences et les limites.
