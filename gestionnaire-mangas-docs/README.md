# Gestionnaire de mangas, manhwa et manhua

Version documentaire : 0.1.0 — initialisée le 7 octobre 2026, stack confirmée le 20 octobre 2026.

## Objectif

Créer une application personnelle fluide pour retrouver, organiser et suivre ses lectures sur Windows et Android, avec le même compte sur les deux appareils. Elle doit rester utilisable hors ligne, importer une bibliothèque pouvant atteindre 10 000 œuvres, rapprocher les entrées de plusieurs sources et synchroniser les progressions sans créer de doublons ni empêcher une correction vers un chapitre inférieur.

Le catalogue partagé regroupe des œuvres canoniques et conserve les titres alternatifs, identifiants externes, descriptions et couvertures de plusieurs fournisseurs. Les données personnelles — progression, notes, évaluations et listes — restent distinctes des métadonnées du catalogue.

La vision future comprend des notes globales ou par chapitre, de vraies tier lists personnalisables, des tops par genre ou tag, des recommandations explicables et un assistant RAG. L'application n'est pas définie comme un lecteur distribuant les pages des mangas.

## État réel

Ce dossier conserve la spécification initiale et les évolutions documentées. Le dépôt parent contient désormais un client Flutter avec bibliothèque SQLite locale et un socle d’identité ASP.NET Core/PostgreSQL avec migration et sessions testées. Connexion e-mail Flutter et synchronisation privée sont désormais raccordées ; imports locaux avec aperçu/reprise et export CSV sont disponibles. Envoi SMTP/API testé localement avec Mailpit ; configuration du compte e-mail de production, Google natif et worker restent à réaliser ; la CI doit être exécutée sur le dépôt distant. Voir [les imports livrés et leurs limites](docs/CLIENT_IMPORTS.md). Voir le [guide serveur](../backend/README.md). Les commandes réellement disponibles figurent dans le [README du dépôt](../README.md), et l’état détaillé dans TASKS. Voir [le premier incrément local](docs/LOCAL_LIBRARY.md).

Les mentions **Confirmé**, **Proposé** et **Ouvert** distinguent les demandes établies des choix techniques de travail. Une proposition ne devient pas une validation utilisateur parce qu'elle apparaît dans plusieurs fichiers.

## Contraintes confirmées

- Windows et Android ; même compte, synchronisation entre appareils.
- Offline-first : la bibliothèque et les modifications locales n'attendent pas le réseau.
- Jusqu'à 10 000 œuvres dans une bibliothèque personnelle ; affichage et import non bloquants.
- Un seul rôle produit : `USER`. Les identités de worker sont des comptes techniques, pas un rôle supplémentaire dans l'application.
- R1 : chaque œuvre possède exactement un type parmi manga, manhwa, manhua et autre pour le MVP. Animes : fonctionnalité future confirmée, hors MVP et sans dépendance bloquante pour sa livraison.
- R2 : maximum de progression à l'intégration initiale ; ensuite dernière modification, avec possibilité de diminuer la progression.
- Infrastructure de production totale : 1 Go de RAM et 4 vCPU, pas 1 Go par service.
- Catalogue progressif ; plusieurs sources ; conservation de la provenance et des données brutes nécessaires au retraitement.
- Traitements lourds exécutables par une machine externe interchangeable. Exemple actuel : Windows, i5, quatre cœurs autour de 3 GHz, 16 Go de RAM.
- Réglages des tiers personnalisables ; classement fondé sur l'ordre, pas sur leur nom.

Voir [REQUIREMENTS](docs/REQUIREMENTS.md), [DOMAIN](docs/DOMAIN.md) et [OPEN_QUESTIONS](docs/OPEN_QUESTIONS.md).

## Stack de travail

| Partie | Proposition conservée de la discussion | Statut |
| --- | --- | --- |
| Client | Flutter / Dart pour Windows et Android | Confirmé par l’utilisateur le 20 octobre 2026 |
| Données locales | SQLite ; couche d'accès typée à sélectionner | SQLite confirmé le 20 octobre 2026 ; bibliothèque à choisir |
| API | ASP.NET Core / C# | Confirmé par l’utilisateur le 20 octobre 2026 |
| Données serveur | PostgreSQL | Confirmé par l’utilisateur le 20 octobre 2026 |
| Jobs | Tables PostgreSQL et ordonnanceur léger | Proposé pour le budget mémoire |
| Worker | Programme autonome, protocole HTTP ; implémentation .NET proposée | Langage et distribution à confirmer |
| Traitements IA futurs | Modules ou processus spécialisés séparés | Différé |

Les versions exactes seront épinglées dans les fichiers de projet lors de l'initialisation, après contrôle de compatibilité et mesure de mémoire. Aucun numéro de version fictivement installé n'est indiqué.

## Architecture rapide

Le client lit SQLite et écrit ses opérations dans une outbox locale. L'API authentifie, applique les règles métier, valide les opérations et écrit PostgreSQL. Le serveur attribue les jobs ; le worker externe les réclame, traite les entrées puis renvoie résultats et provenance. Le worker n'accède jamais directement à PostgreSQL.

```mermaid
flowchart TD
  UI["Client Windows / Android"] --> LOCAL["SQLite et outbox"]
  LOCAL --> API["API et services métier"]
  API --> DB["PostgreSQL : catalogue, données privées, jobs"]
  WORKER["Worker portable"] --> API
  API --> SOURCES["Connecteurs externes"]
  WORKER --> COMPUTE["Normalisation, matching, traitements lourds"]
```

## Fonctionnalités par livraison

1. Bibliothèque locale, recherche, fiches, ajout et modification de progression.
2. Compte et synchronisation entre Windows/Android ; reprise après coupure.
3. Import/export CSV, rapprochement progressif, file de cas ambigus.
4. Premier connecteur de tracker réellement vérifié, puis autres connecteurs selon leurs capacités.
5. Catalogue enrichi, refresh automatique ciblé et bouton d'actualisation prioritaire.
6. Notes, tier lists et tops ; ensuite expérimentation de recommandations/RAG.

La numérotation n'autorise pas à repousser les tests de synchronisation, la protection des données ou la restauration jusqu'à la fin. Ces garanties accompagnent chaque incrément. Les étapes détaillées figurent dans [ROADMAP](ROADMAP.md).

## Structure documentaire

| Fichier | Rôle |
| --- | --- |
| [AGENTS.md](AGENTS.md) | Instructions aux agents de code |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Composants, frontières et flux |
| [ROADMAP.md](ROADMAP.md) | Phases et critères de sortie |
| [TASKS.md](TASKS.md) | Travail concret, dépendances, état réel |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Conventions de contribution |
| [CHANGELOG.md](CHANGELOG.md) | Historique livré |
| [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) | Besoins et critères d'acceptation |
| [docs/DOMAIN.md](docs/DOMAIN.md) | Règles métier et invariants |
| [docs/DATABASE.md](docs/DATABASE.md) | Modèle serveur et modèle local |
| [docs/API.md](docs/API.md) | Contrats HTTP cibles |
| [docs/SYNC.md](docs/SYNC.md) | Hors ligne, conflits, trackers |
| [docs/IMPORT_EXPORT.md](docs/IMPORT_EXPORT.md) | CSV, validation, reprise et exports |
| [docs/MATCHING.md](docs/MATCHING.md) | Identité des œuvres, scores et corrections |
| [docs/DATA_PIPELINE.md](docs/DATA_PIPELINE.md) | RAW → traitements → sélection |
| [docs/WORKER.md](docs/WORKER.md) | Exécution autonome et protocole de jobs |
| [docs/UX.md](docs/UX.md) | Écrans et états dégradés |
| [docs/TESTING.md](docs/TESTING.md) | Validation métier, intégration et charge |
| [docs/OPERATIONS.md](docs/OPERATIONS.md) | Déploiement, budget, sauvegarde et incidents |
| [docs/SECURITY.md](docs/SECURITY.md) | Comptes, secrets et isolation |
| [docs/OBSERVABILITY.md](docs/OBSERVABILITY.md) | Mesures, logs, audit et diagnostics |
| [docs/RECOMMENDATIONS.md](docs/RECOMMENDATIONS.md) | Préférences, expériences, RAG et spoilers |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Décisions et propositions argumentées |
| [docs/OPEN_QUESTIONS.md](docs/OPEN_QUESTIONS.md) | Choix restant à trancher |
| [docs/GLOSSARY.md](docs/GLOSSARY.md) | Vocabulaire commun |
| [docs/SOURCES.md](docs/SOURCES.md) | Références et limites de vérification |

## Structure de code cible

```text
apps/client/                   # Flutter, données locales et UI
backend/src/Api/                # HTTP, authentification, DTO
backend/src/Application/        # Cas d'usage et orchestration
backend/src/Domain/             # Règles et contrats métier
backend/src/Infrastructure/     # PostgreSQL, connecteurs, ordonnanceur
backend/tests/                 # Tests métier et intégration
worker/                        # Hôte autonome et handlers
contracts/                     # OpenAPI et schémas versionnés
fixtures/                      # Données synthétiques reproductibles
infra/                         # Déploiement et configuration exemple
docs/                          # Documentation ci-dessus
```

Ces dossiers sont la structure cible ; `apps/client` et `backend/src/Api` existent dans le dépôt parent. Les autres composants restent à livrer. L’archive documentaire initiale ne contient que la documentation.

## Installation et lancement à rendre possibles

Préparer Git, le SDK Flutter, l'outillage Windows/Android, le SDK .NET et PostgreSQL compatibles avec les versions choisies. Un `.env.example` documentera toutes les variables sans aucun secret. Les accès API externes ne sont nécessaires qu'aux connecteurs correspondants.

Convention envisagée après création des projets :

```bash
# Depuis apps/client
flutter pub get
flutter run -d windows

# Depuis backend
dotnet restore
dotnet run --project src/Api
dotnet test

# Depuis worker, projet à créer
dotnet run --project src/Worker
```

Android nécessitera un appareil ou émulateur identifié par Flutter. La distribution finale doit permettre de lancer un programme worker configuré une première fois sans lancer une suite de commandes à chaque traitement.

## Configuration cible

Les noms ci-dessous sont une convention proposée, pas un parser existant : `API_BASE_URL`, `DATABASE_CONNECTION`, `AUTH_SIGNING_KEY`, `TOKEN_ENCRYPTION_KEY`, `WORKER_TOKEN`, `WORKER_MAX_PARALLELISM`, `WORKER_MAX_MEMORY_MB`, `LOG_LEVEL` et paramètres de chaque connecteur. Ne pas mettre de secret serveur dans le client. Les limites, TTL et seuils sont versionnés et documentés dans les contrats.

## Comment utiliser ce dossier avec Codex

Demander d'abord la lecture de `AGENTS.md`, `README.md`, `TASKS.md` et des documents du sous-système concerné. Choisir une tâche dont les dépendances sont satisfaites ; implémenter, vérifier puis mettre son état à jour. Les fonctionnalités futures n'impliquent pas leur développement anticipé. La stack est confirmée ; les versions et bibliothèques restent à sélectionner avant de rendre les projets compilables. Voir `OPEN_QUESTIONS.md`.

L’archive initiale et les fichiers de synthèse historiques ne décrivent pas les développements ultérieurs. Le README du dépôt, TASKS et les preuves datées font foi sur l’état actuel.
