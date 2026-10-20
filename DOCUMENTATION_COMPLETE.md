# Documentation complète — Gestionnaire de mangas, manhwa et manhua

Version 0.1.0 — 7 octobre 2026. Compilation des 26 fichiers du dossier projet. Les besoins confirmés, propositions et questions ouvertes restent distingués. Aucun code applicatif livré.

## Sommaire
- [README.md](#readme)
- [docs/REQUIREMENTS.md](#requirements)
- [docs/DOMAIN.md](#domain)
- [ARCHITECTURE.md](#architecture)
- [docs/DATABASE.md](#database)
- [docs/API.md](#api)
- [docs/SYNC.md](#sync)
- [docs/IMPORT_EXPORT.md](#import-export)
- [docs/MATCHING.md](#matching)
- [docs/DATA_PIPELINE.md](#data-pipeline)
- [docs/WORKER.md](#worker)
- [docs/UX.md](#ux)
- [docs/RECOMMENDATIONS.md](#recommendations)
- [docs/OBSERVABILITY.md](#observability)
- [docs/SECURITY.md](#security)
- [docs/TESTING.md](#testing)
- [docs/OPERATIONS.md](#operations)
- [ROADMAP.md](#roadmap)
- [TASKS.md](#tasks)
- [AGENTS.md](#agents)
- [CONTRIBUTING.md](#contributing)
- [docs/DECISIONS.md](#decisions)
- [docs/OPEN_QUESTIONS.md](#open-questions)
- [CHANGELOG.md](#changelog)
- [docs/GLOSSARY.md](#glossary)
- [docs/SOURCES.md](#sources)


---

<a id="readme"></a>

## README.md

### Gestionnaire de mangas, manhwa et manhua

Version documentaire : 0.1.0 — 7 octobre 2026.

#### Objectif

Créer une application personnelle fluide pour retrouver, organiser et suivre ses lectures sur Windows et Android, avec le même compte sur les deux appareils. Elle doit rester utilisable hors ligne, importer une bibliothèque pouvant atteindre 10 000 œuvres, rapprocher les entrées de plusieurs sources et synchroniser les progressions sans créer de doublons ni empêcher une correction vers un chapitre inférieur.

Le catalogue partagé regroupe des œuvres canoniques et conserve les titres alternatifs, identifiants externes, descriptions et couvertures de plusieurs fournisseurs. Les données personnelles — progression, notes, évaluations et listes — restent distinctes des métadonnées du catalogue.

La vision future comprend des notes globales ou par chapitre, de vraies tier lists personnalisables, des tops par genre ou tag, des recommandations explicables et un assistant RAG. L'application n'est pas définie comme un lecteur distribuant les pages des mangas.

#### État réel

Ce dossier constitue une spécification initiale détaillée, pas une application déjà développée. Aucun backend, client, worker, fichier de dépendances, migration ni pipeline CI n'est livré ici. Les commandes de lancement ci-dessous sont des cibles à rendre exécutables pendant l'initialisation du dépôt.

Les mentions **Confirmé**, **Proposé** et **Ouvert** distinguent les demandes établies des choix techniques de travail. Une proposition ne devient pas une validation utilisateur parce qu'elle apparaît dans plusieurs fichiers.

#### Contraintes confirmées

- Windows et Android ; même compte, synchronisation entre appareils.
- Offline-first : la bibliothèque et les modifications locales n'attendent pas le réseau.
- Jusqu'à 10 000 œuvres dans une bibliothèque personnelle ; affichage et import non bloquants.
- Un seul rôle produit : `USER`. Les identités de worker sont des comptes techniques, pas un rôle supplémentaire dans l'application.
- R1 : chaque œuvre possède exactement un type parmi manga, manhwa, manhua et autre.
- R2 : maximum de progression à l'intégration initiale ; ensuite dernière modification, avec possibilité de diminuer la progression.
- Infrastructure de production totale : 1 Go de RAM et 4 vCPU, pas 1 Go par service.
- Catalogue progressif ; plusieurs sources ; conservation de la provenance et des données brutes nécessaires au retraitement.
- Traitements lourds exécutables par une machine externe interchangeable. Exemple actuel : Windows, i5, quatre cœurs autour de 3 GHz, 16 Go de RAM.
- Réglages des tiers personnalisables ; classement fondé sur l'ordre, pas sur leur nom.

Voir [REQUIREMENTS](#requirements), [DOMAIN](#domain) et [OPEN_QUESTIONS](#open-questions).

#### Stack de travail

| Partie | Proposition conservée de la discussion | Statut |
| --- | --- | --- |
| Client | Flutter / Dart pour Windows et Android | Proposé ; validation explicite non retrouvée |
| Données locales | SQLite ; couche d'accès typée à sélectionner | Proposé |
| API | ASP.NET Core / C# | Proposé ; ne pas remplacer par Django au motif qu'un autre projet l'utilise |
| Données serveur | PostgreSQL | Base de travail proposée |
| Jobs | Tables PostgreSQL et ordonnanceur léger | Proposé pour le budget mémoire |
| Worker | Programme autonome, protocole HTTP ; implémentation .NET proposée | Langage et distribution à confirmer |
| Traitements IA futurs | Modules ou processus spécialisés séparés | Différé |

Les versions exactes seront épinglées dans les fichiers de projet lors de l'initialisation, après contrôle de compatibilité et mesure de mémoire. Aucun numéro de version fictivement installé n'est indiqué.

#### Architecture rapide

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

#### Fonctionnalités par livraison

1. Bibliothèque locale, recherche, fiches, ajout et modification de progression.
2. Compte et synchronisation entre Windows/Android ; reprise après coupure.
3. Import/export CSV, rapprochement progressif, file de cas ambigus.
4. Premier connecteur de tracker réellement vérifié, puis autres connecteurs selon leurs capacités.
5. Catalogue enrichi, refresh automatique ciblé et bouton d'actualisation prioritaire.
6. Notes, tier lists et tops ; ensuite expérimentation de recommandations/RAG.

La numérotation n'autorise pas à repousser les tests de synchronisation, la protection des données ou la restauration jusqu'à la fin. Ces garanties accompagnent chaque incrément. Les étapes détaillées figurent dans [ROADMAP](#roadmap).

#### Structure documentaire

| Fichier | Rôle |
| --- | --- |
| [AGENTS.md](#agents) | Instructions aux agents de code |
| [ARCHITECTURE.md](#architecture) | Composants, frontières et flux |
| [ROADMAP.md](#roadmap) | Phases et critères de sortie |
| [TASKS.md](#tasks) | Travail concret, dépendances, état réel |
| [CONTRIBUTING.md](#contributing) | Conventions de contribution |
| [CHANGELOG.md](#changelog) | Historique livré |
| [docs/REQUIREMENTS.md](#requirements) | Besoins et critères d'acceptation |
| [docs/DOMAIN.md](#domain) | Règles métier et invariants |
| [docs/DATABASE.md](#database) | Modèle serveur et modèle local |
| [docs/API.md](#api) | Contrats HTTP cibles |
| [docs/SYNC.md](#sync) | Hors ligne, conflits, trackers |
| [docs/IMPORT_EXPORT.md](#import-export) | CSV, validation, reprise et exports |
| [docs/MATCHING.md](#matching) | Identité des œuvres, scores et corrections |
| [docs/DATA_PIPELINE.md](#data-pipeline) | RAW → traitements → sélection |
| [docs/WORKER.md](#worker) | Exécution autonome et protocole de jobs |
| [docs/UX.md](#ux) | Écrans et états dégradés |
| [docs/TESTING.md](#testing) | Validation métier, intégration et charge |
| [docs/OPERATIONS.md](#operations) | Déploiement, budget, sauvegarde et incidents |
| [docs/SECURITY.md](#security) | Comptes, secrets et isolation |
| [docs/OBSERVABILITY.md](#observability) | Mesures, logs, audit et diagnostics |
| [docs/RECOMMENDATIONS.md](#recommendations) | Préférences, expériences, RAG et spoilers |
| [docs/DECISIONS.md](#decisions) | Décisions et propositions argumentées |
| [docs/OPEN_QUESTIONS.md](#open-questions) | Choix restant à trancher |
| [docs/GLOSSARY.md](#glossary) | Vocabulaire commun |
| [docs/SOURCES.md](#sources) | Références et limites de vérification |

#### Structure de code cible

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

Ces dossiers sont des cibles ; l'archive ne contient que la documentation.

#### Installation et lancement à rendre possibles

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

#### Configuration cible

Les noms ci-dessous sont une convention proposée, pas un parser existant : `API_BASE_URL`, `DATABASE_CONNECTION`, `AUTH_SIGNING_KEY`, `TOKEN_ENCRYPTION_KEY`, `WORKER_TOKEN`, `WORKER_MAX_PARALLELISM`, `WORKER_MAX_MEMORY_MB`, `LOG_LEVEL` et paramètres de chaque connecteur. Ne pas mettre de secret serveur dans le client. Les limites, TTL et seuils sont versionnés et documentés dans les contrats.

#### Comment utiliser ce dossier avec Codex

Demander d'abord la lecture de `AGENTS.md`, `README.md`, `TASKS.md` et des documents du sous-système concerné. Choisir une tâche dont les dépendances sont satisfaites ; implémenter, vérifier puis mettre son état à jour. Les fonctionnalités futures n'impliquent pas leur développement anticipé. Les points de stack bloquant l'initialisation sont dans `OPEN_QUESTIONS.md`.

Le dossier peut être copié à la racine d'un dépôt GitHub. L'état doit ensuite refléter le code réel ; cette version initiale ne prétend pas qu'une fonctionnalité est déjà implémentée.


---

<a id="requirements"></a>

## docs/REQUIREMENTS.md

### Besoins et critères d'acceptation

#### Lecture de cette spécification

`C` = confirmé par la discussion ; `P` = proposition pour rendre le comportement implémentable ; `F` = vision future. Les critères techniques chiffrés sont des objectifs proposés à mesurer, pas des résultats déjà obtenus. Les IDs permettent de relier besoin, tâche et test.

#### Acteur et périmètre

Un seul acteur produit, `USER`, propriétaire de sa bibliothèque. Plusieurs utilisateurs peuvent avoir le même titre dans leurs bibliothèques ; cela ne crée pas plusieurs œuvres dans le catalogue. Le catalogue est partagé ; progression, notes, tiers et tops sont privés par défaut. Le worker et l'exploitation sont des identités techniques distinctes, sans tableau de bord superviseur imposé.

##### REQ-001 — Plateformes et compte — C

Windows et Android, même compte sur PC et téléphone. Le profil local doit être isolé par compte.

Acceptation : connexion sur deux appareils ; récupération de la bibliothèque ; déconnexion n'affichant aucune donnée du précédent utilisateur au suivant. La première connexion peut nécessiter Internet ; la consultation ultérieure fonctionne hors ligne.

##### REQ-002 — Hors ligne — C

Afficher bibliothèque, fiches déjà connues, titres, notes présentes et progression sans API. Ajouter/modifier localement et conserver une file durable pour reconnexion.

Acceptation : mode avion, modification, fermeture complète, redémarrage puis reconnexion ; opération conservée, envoyée une fois sémantiquement et convergente. Recherche distante/cover non mise en cache restent indisponibles avec état clair.

##### REQ-003 — Bibliothèque volumineuse — C

10 000 œuvres ; listes paginées ou virtualisées, recherches indexées, chargement progressif des images. Ne pas demander de classer toute la bibliothèque.

Acceptation : fixture reproductible ; navigation et saisie restent réactives pendant import/sync ; aucune allocation de 10 000 images ; recherche présente les résultats sans télécharger le catalogue complet.

##### REQ-010 — Œuvre et type — C

Chaque œuvre a exactement un type : `MANGA`, `MANHWA`, `MANHUA`, `OTHER`. Genre et tags sont des classifications multiples distinctes. Les conflits de type sont conservés comme observations sources puis résolus pour le champ canonique.

Acceptation : contrainte DB et validation API ; aucun tableau de types sur `work`. Type `OTHER` possible si indéterminé ; ne pas l'inférer d'une traduction française.

##### REQ-011 — Titres et recherche — C

Titre principal, titres alternatifs, langues et formes normalisées. Recherche tolérante aux accents, casse et petites fautes ; accès exact par ID lorsqu'il existe.

Acceptation : chercher un titre alternatif retrouve la même œuvre ; le titre original est préservé ; une normalisation ne fusionne pas deux homonymes. L'algorithme de classement est versionné.

##### REQ-012 — Fiche et données multisources — C

Afficher les métadonnées disponibles sans attendre leur complétude : type, statut de publication, description sélectionnée, auteurs, genres/tags, cover si disponible, titres alternatifs et liens aux fournisseurs. Afficher la fraîcheur utile et permettre d'examiner la provenance.

Acceptation : valeurs manquantes distinguées de zéro ; plusieurs descriptions stockées séparément ; aucune supposition de statut « terminé » à partir d'une absence de mises à jour.

##### REQ-013 — Actualisation explicite — C

Bouton « Actualiser maintenant » priorisant la récupération au lieu d'attendre le scheduler. Ancienne fiche toujours utilisable pendant le job ; états en attente/en cours/terminé/erreur.

Acceptation : clics répétés réutilisant le job actif ; quotas et disponibilité respectés ; timestamp de vérification avancé même lorsque le contenu reste identique ; aucune donnée personnelle changée.

##### REQ-020 — Progression personnelle — C

Saisir chapitre, boutons +/−, valeur absolue et correction vers le bas. Chapitres fractionnaires et spéciaux nécessitent la convention Q06. Statuts personnels proposés : `PLANNED`, `READING`, `PAUSED`, `COMPLETED`, `DROPPED`.

Acceptation : valeur négative refusée ; valeur inconnue distincte de chapitre 0 ; relire n'est pas un abandon ; volume/chapitre pas additionnés sans mapping. Ne pas forcer `COMPLETED` uniquement sur la base d'un nombre de chapitres externe.

##### REQ-021 — Fusion initiale — C

Pendant la première intégration d'une entrée, retenir la plus grande progression comparable des sources importées. Une numérotation incompatible n'entre pas dans MAX.

Acceptation : valeurs 30/50/42 → 50 à l'initialisation ; doublon de ligne n'ajoutant pas une œuvre ; trace des valeurs et du groupe d'initialisation. Les sources intégrées ultérieurement ne réinitialisent pas une entrée déjà active.

##### REQ-022 — Modifications ultérieures — C

Après initialisation, la dernière modification remplace l'ancienne, même si elle réduit la progression. Les révisions sont strictement ordonnées. Une horloge de téléphone décalée ne suffit pas à prouver l'ordre de changements concurrents.

Acceptation : passage volontaire 80 → 20 se propage ; ancien écho tracker n'annule pas la correction ; concurrence sans ordre crédible crée une résolution visible, sans MAX silencieux. La stratégie temporelle exacte reste une proposition dans `SYNC.md`.

##### REQ-023 — Synchronisation de trackers — C / portée à vérifier

Connecter des sources pour importer/synchroniser la bibliothèque. Distinguer fournisseurs de catalogue et trackers de progression. Direction autorisée et champs synchronisables configurés par adaptateur.

Acceptation : connecteur n'écrivant que si sa capacité et l'accord de connexion le permettent ; matching vérifié avant écriture ; token expiré signalé ; déconnexion conservant les données personnelles déjà importées. Liste et ordre des trackers restent Q07/Q08.

##### REQ-030 — CSV et reprise — C

Importer au minimum titre + chapitre, même sans description ni ID. Preview, mapping, erreurs par ligne, import non bloquant et matching en arrière-plan. Export utile pour conserver la bibliothèque.

Acceptation : 10 000 lignes traitées par batches ; reprise après crash ; bilan exhaustif où chaque ligne a un état ; CSV ambigu jamais forcé sur un candidat arbitraire. Notes/tops nécessitent aussi un export structuré futur, CSV seul insuffisant.

##### REQ-031 — Résolution d'identité — C

Comparer plusieurs critères et utiliser IDs/liens externes quand fiables. Une entrée non rapprochée reste visible. Montrer les cas ambigus et permettre une décision personnelle.

Acceptation : titre seul avec deux candidats plausibles → revue ; sequel/adaptation non confondus ; erreur corrigeable sans supprimer progression/notes ; score et version consultables.

##### REQ-040 — Catalogue progressif — C

Enrichissement par lots et à la demande ; actualisation ciblée selon usage, ancienneté et statut. Pas de scan permanent de centaines de milliers d'œuvres.

Acceptation : les œuvres actives prioritaires ; absence de worker lourd ne bloquant pas le produit ; jobs dédupliqués ; interdictions/limites des sources prises en compte avant import massif.

##### REQ-041 — Provenance et reproductibilité — C

Conserver données brutes pertinentes, versions, hashes, traitements, paramètres, seed si applicable, sorties originales et raisons de sélection. Réexécuter un pipeline depuis des entrées archivées.

Acceptation : une description affichée remonte jusqu'à ses sources et au run ; nouvelle version du nettoyeur retraitable même si RAW inchangé ; reproduction déterministe testée et garantie LLM limitée explicitement.

##### REQ-042 — Worker autonome — C

Le programme s'exécute sur PC Windows ou autre machine de calcul ; après configuration initiale il se connecte et traite automatiquement les jobs compatibles. Exemple : i5 quatre cœurs, 16 Go RAM. Peut être arrêté à tout moment.

Acceptation : configuration durable ; credentials dédiés ; aucun accès DB ; budget borné ; lease expiré repris ; résultat tardif refusé ; bilan de session ; reprise sans intervention manuelle.

##### REQ-043 — Covers — C / stratégie ouverte

Conserver URL et métadonnées/provenance. Stockage permanent de toutes les images non décidé. Cache local limité possible.

Acceptation : fallback visuel si URL cassée ; pas d'images en BLOB PostgreSQL par défaut ; la suppression d'un cache ne supprime pas l'œuvre ; URLs d'images non considérées comme immuables.

##### REQ-050 — Notes personnelles — F, besoin explicitement demandé

Une note globale libre et évolutive pour dire « de quoi parle cette œuvre ? ». Notes ponctuelles ou plages facultatives ; aucune obligation de rédiger un récap après chaque chapitre. Relire reste un usage normal.

Acceptation future : global sans position accepté ; plusieurs notes spécifiques ; historique de modifications utile ; notes privées et synchronisées ; version créée à une progression connue mais périmètre de spoilers non déduit automatiquement de cette seule date.

##### REQ-051 — Tier lists personnalisables — F, besoin explicitement demandé

Créer catégories libres, renommables, ordonnées ; ordonner les œuvres dans chaque catégorie. Évaluation facultative ; une œuvre peut être dans plusieurs listes de contextes distincts.

Acceptation future : ordre déterminant, noms sans effet sur le rang ; déplacement inter-tier durable ; liste partielle permise ; affichage compact pour les grands volumes ; classement absent distinct d'une mauvaise note.

##### REQ-052 — Tops et contextes — F

Top 100 ou taille personnalisée, tops par genres/tags, listes thématiques. Distinction entre tags descriptifs et listes de préférence. Capacité de liste facultative ; comportement de débordement explicite.

Acceptation future : même œuvre dans Top Fantasy et Top Manhwa ; filtre canonique ne modifiant pas automatiquement la liste manuelle ; pas de rang global calculé en mélangeant des contextes incomparables.

##### REQ-060 — Recommandations explicables — F

S'appuyer sur rangs, tags, notes, historique et nouveautés disponibles. Montrer raisons, version, jeux d'entrée et facteurs pertinents. L'utilisateur veut mesurer ce qu'il possède et expliquer les résultats.

Acceptation future : comparaison de versions à snapshot identique ; non classé ≠ négatif ; différence entre score de ranking et probabilité ; scores de matching/recommandation calibrés avant toute présentation probabiliste.

##### REQ-061 — RAG personnel — F

Recherche et questions sur catalogue et notes ; contexte de reprise sans spoiler lorsque les entrées le permettent. Filtrage avant récupération et génération, source des réponses et refus d'inventer si données insuffisantes.

Acceptation future : isolation entre comptes ; contenu post-progression exclu ; global sans frontière explicite exclu du mode strict ; métadonnées officielles potentiellement spoilantes traitées avec prudence ; citations vers les notes réellement utilisées.

#### Exigences non fonctionnelles proposées

| ID | Objectif de validation | Méthode |
| --- | --- | --- |
| NFR-01 | Réaction UI courante < 100 ms hors traitement lourd | Mesure instrumentée sur PC et Android de référence |
| NFR-02 | Recherche locale 10 000 titres : p95 < 300 ms après indexation | Fixture, requêtes variées, versions et hardware enregistrés |
| NFR-03 | Page serveur courante : p95 < 500 ms hors fournisseurs | Charge modérée définie, résultats consignés |
| NFR-04 | API + DB + OS dans 1 Go total sans OOM | Test prolongé import + sync + jobs légers |
| NFR-05 | Aucune perte d'opération locale acquittée par SQLite | Injection d'arrêts et reprise |
| NFR-06 | Restauration complète vérifiée avant exposition | Restore sur environnement isolé |
| NFR-07 | Résultats déterministes identiques pour pipeline déclaré déterministe | Comparaison hashes et fixtures |

Ces seuils sont négociables selon les mesures. Ils ne fixent pas un nombre d'utilisateurs simultanés encore inconnu.


---

<a id="domain"></a>

## docs/DOMAIN.md

### Modèle métier et invariants

#### Objets fondamentaux

`Work` : identité canonique d'une œuvre. `SourceWork` : identité chez un fournisseur. `LibraryEntry` : relation privée entre un utilisateur et une œuvre, ou une entrée provisoire en attente de rapprochement. `ReadingProgress` : position personnelle, distincte d'une sortie disponible. `MetadataObservation` : information proposée par une source. `SelectedMetadata` : valeur actuellement affichée et raison de sélection.

Le nombre d'œuvres du catalogue n'est ni le nombre de lignes CSV, ni la taille de toutes les bibliothèques additionnées.

#### R1 — Un type unique

`work.type ∈ {MANGA, MANHWA, MANHUA, OTHER}` et non nul. Les fournisseurs peuvent utiliser d'autres typologies ; leur valeur originale est archivée et un mapping versionné propose le type interne. Pays d'origine et langue initiale sont des indices, pas une preuve absolue. Traduction française d'un manhwa → toujours manhwa si identité connue.

Les tags/genres sont multiples et ne remplacent pas le type. Roman source, adaptation BD, anime et suite sont des identités distinctes reliables par `work_relation`. L'application suit d'abord les œuvres dans le périmètre défini ; ne pas importer automatiquement les autres médias.

#### R2 — Initialisation MAX, puis dernière modification

La première intégration agrège les progressions comparables connues dans un groupe d'initialisation. `MAX(30,50,42)=50`. Après finalisation, toute modification normale suit l'ordre des modifications, y compris `80 → 20`.

Le groupe n'est pas rouvert par chaque resynchronisation ou par ajout d'un nouveau connecteur. Si un tracker nouvellement connecté possède un état incompatible sans horodatage crédible, présenter une décision, ne pas utiliser MAX silencieusement. Les chapitres de traductions ou éditions incompatibles ne sont pas comparés sans mapping.

Le « temps strictement croissant » devient une révision logique serveur strictement croissante pour les mutations committées, avec horodatages physiques de diagnostic. Cette proposition évite de dépendre uniquement de l'horloge Windows/Android. Elle ne garantit pas de connaître la vraie chronologie de deux modifications offline concurrentes ; voir `SYNC.md`.

#### R3 — Provenance et transformations

Une donnée brute externe utile est conservée séparément de ses transformations. Toute transformation importante expose ses entrées, sa version, sa configuration et les paramètres nécessaires à son explication/reproduction. RAW ne change pas après insertion ; nettoyage et correction produisent de nouveaux résultats.

Cela ne signifie pas archiver éternellement des tokens ou des données privées non nécessaires. Les obligations de suppression/rétention et les conditions des sources encadrent la conservation. Les secrets sont exclus avant constitution du RAW catalogue.

#### R4 — Séparation catalogue/personnel

Metadata refresh n'altère pas progression, notes ni rangs. Les notes privées ne sont pas proposées comme description publique. Les transformations privées conservent leur `user_id`. Aucun matching ne change le propriétaire d'une entrée.

#### R5 — Identité avant fusion

Un ID externe est unique à l'intérieur de son fournisseur. Un titre n'est pas une clé primaire et peut être homonyme. Une correspondance proposée, confirmée et rejetée sont des décisions différentes. Une fusion d'œuvres nécessite une preuve et une possibilité de correction. Deux entrées d'un même utilisateur fusionnées exigent une décision de progression et de notes, pas une suppression arbitraire.

#### R6 — Écriture idempotente

Une opération utilisateur porte un UUID stable. Le même ID avec le même payload retourne le résultat initial ; le même ID avec un autre payload retourne une erreur. Une reconnexion ne double pas les effets.

Un résultat de traitement possède une identité de calcul et une publication unique. Plusieurs essais LLM peuvent produire des sorties différentes ; chaque essai reste distinct et une seule sortie est publiée pour un job donné. Dédupliquer ≠ démontrer le déterminisme.

#### R7 — Évaluation facultative et contextuelle

Une bibliothèque peut avoir 10 000 entrées dont seulement quelques centaines classées. L'absence d'évaluation est inconnue, jamais « mauvais ». Les tiers appartiennent à une liste d'un utilisateur ; ordre des catégories puis ordre des items. Le label `S`, `Incroyable` ou `Peak` n'a pas de valeur mathématique intrinsèque.

Le rang n'est comparable qu'au sein de la même liste et de sa version. Un tier 1 d'un Top Combats ne signifie pas automatiquement meilleure œuvre globale. Un changement de nom ne change pas le classement ; un déplacement oui.

#### R8 — Notes libres

Note globale modifiable sans plage de chapitres obligatoire. Notes spécifiques sur position/plage facultatives. Périmètre de spoilers distinct de la position de lecture enregistrée lors de la rédaction : l'utilisateur peut savoir des éléments au-delà de sa progression.

Rédiger, ne rien rédiger ou relire sont tous des usages valides. Aucune fonction ne force un récap par chapitre ou transforme ces notes en commentaires sociaux.

#### R9 — Actualisation sans blocage

Afficher les données présentes ; une demande prioritaire déclenche un job dédupliqué. L'ancien contenu reste accessible. `last_checked_at` désigne une vérification réussie ; `last_changed_at` un changement constaté ; ils ne sont pas interchangeables.

#### R10 — Worker remplaçable

PC, VPS, VM, conteneur : même rôle logique de calcul. La queue et l'autorité de publication restent serveur. Un worker disparu ne bloque pas définitivement un job ; lease et fencing déterminent qui peut rendre un résultat.

#### Numérotation proposée

Progression numérique en décimal exact, API en chaîne comme `"73"` ou `"73.5"`. Le cas « spécial », « prologue » ou édition incompatible nécessite `chapter_label` et `numbering_scope`. Une donnée externe inconnue n'est pas transformée en zéro. `NULL` = pas de position connue ; `"0"` = position zéro explicite.

Un `chapter_end` doit être ≥ `chapter_start` dans la même numérotation. Les chapitres maximaux disponibles doivent être contextualisés par langue/édition/source. « 18 chapitres de retard » n'est affiché que si la différence est réellement comparable ; les labels spéciaux ne se soustraient pas.

#### Statuts proposés

Publication : `UNKNOWN`, `ONGOING`, `COMPLETED`, `HIATUS`, `CANCELLED`. Lecture : `PLANNED`, `READING`, `PAUSED`, `COMPLETED`, `DROPPED`. Les transitions sont des choix utilisateur, sans automates restrictifs inutiles. Les suppressions utilisent des tombstones pour la sync.

Jobs : `PENDING`, `LEASED`, `RUNNING`, `SUCCEEDED`, `FAILED`, `DEAD_LETTER`, `CANCELLED`. Matching : `PENDING`, `AUTO_MATCHED`, `NEEDS_REVIEW`, `MANUAL_MATCHED`, `REJECTED`, `UNMATCHED`. Ces états ne sont pas interchangeables avec l'état d'une entrée de bibliothèque.

#### Exemples de comportement

| Situation | Résultat attendu |
| --- | --- |
| CSV 42 et tracker 50 au premier import comparable | Initialisation à 50, provenance des deux |
| Ensuite saisie volontaire 20 | 20 devient la nouvelle progression |
| Tracker réémet 50 sans nouvelle modification | Écho ignoré, pas de remontée à 50 |
| Deux titres identiques, auteurs différents | Candidats distincts ; pas de fusion automatique |
| RAW identique, nettoyeur nouvelle version | Traitement nouveau possible |
| RAW changé seulement sur popularité | Pas de nouveau nettoyage de description identique |
| Description ancienne calculée après une nouvelle | Historique conservé, sélection actuelle protégée |
| Tier renommé, ordre intact | Préférence de rang intacte |
| Note globale sans périmètre | Utilisable en recherche normale, exclue du RAG strict anti-spoiler |


---

<a id="architecture"></a>

## ARCHITECTURE.md

### Architecture technique

#### Statut et principes

Les contraintes produit sont confirmées ; l'assemblage Flutter + ASP.NET Core + PostgreSQL est une proposition de travail issue de la discussion. Avant de créer les projets, acter les choix Q01–Q04 de `docs/OPEN_QUESTIONS.md`.

Architecture à trois responsabilités : présentation locale, application/métier via API, stockage. Le worker est un exécuteur des jobs de la couche application, pas une quatrième autorité métier. Le client possède une copie locale utile ; le serveur est l'autorité de convergence inter-appareils et des données partagées.

#### Composants

| Composant | Responsabilité | Ne doit pas faire |
| --- | --- | --- |
| UI Flutter | Afficher, filtrer, saisir, montrer les états | Attendre un fetch pour toute lecture locale |
| Application client | Cas d'usage, transactions locales, outbox | Appeler la DB serveur |
| SQLite | Bibliothèque privée locale, projection catalogue utile, file de sync | Copier tout le RAW du serveur |
| Sync client | Push/pull, retry, remapping d'IDs, conflits | Recalculer MAX à chaque connexion |
| API | Identité, DTO, limites, erreurs, contrats | Exécuter un LLM dans la requête |
| Services métier | Initialisation, progression, sélection, résolution | Mélanger données de plusieurs propriétaires |
| Infrastructure | SQL, connecteurs, transactions, ordonnanceur | Inventer des règles métier |
| PostgreSQL | État convergent, provenance, jobs, audit | Être exposé directement aux appareils |
| Worker externe | Revendiquer, traiter, rendre un résultat versionné | Publier directement les données canoniques |

#### Organisation cible

Le backend est un monolithe modulaire avec modules `Identity`, `Catalog`, `Library`, `Synchronization`, `Imports`, `Matching`, `Processing` et, plus tard, `Preferences` et `Assistant`. Quelques projets .NET suffisent ; un module ne nécessite pas un processus séparé.

La couche Domain porte les invariants sans dépendre HTTP. Application orchestre des transactions et des interfaces de persistance. Infrastructure implémente ces interfaces ; Api traduit requêtes/réponses. La séparation des repositories peut rester légère : pas de repository générique qui cache des requêtes inefficaces, pas de CQRS complet imposé.

Le client est organisé par fonctions : `library`, `work_detail`, `search`, `import`, `sync_status`, `settings`, puis `notes` et `lists`. Un repository local fournit les listes paginées et observables. Une modification met à jour l'état affiché après commit SQLite. Les traitements d'import et indexation locale s'exécutent sans bloquer le thread UI.

#### Flux de progression

1. L'utilisateur passe de 73 à 74.
2. Transaction SQLite : nouvelle projection et opération durable avec `operation_id`, `device_id`, `device_seq`, `base_revision` et version du payload.
3. L'UI affiche 74 et l'état « à synchroniser ».
4. Sync envoie l'opération ; l'API déduplique et applique R2.
5. PostgreSQL enregistre état, résultat d'opération et événement de change feed dans la même transaction.
6. Le client conserve l'accusé serveur puis récupère les changements ; les autres appareils reçoivent 74.

Une coupure entre 4 et 6 conduit à renvoyer la même opération, pas à ajouter un deuxième chapitre. Le contrat de progression utilise une valeur absolue, pas un simple `increment` côté serveur.

#### Flux d'import

Fichier → validation locale/serveur → preview → confirmation → lignes persistées → candidats → matching → entrées de bibliothèque. L'entrée personnelle peut exister sans matching final : l'utilisateur continue à lire. Les lignes ambiguës alimentent une liste de résolution ; aucun scan externe séquentiel ne bloque tout le fichier.

Les connecteurs enrichissent progressivement le catalogue. Un premier import regroupe les valeurs connues pour appliquer MAX une seule fois. La frontière d'initialisation et les imports ultérieurs sont décrits dans `docs/SYNC.md`.

#### Flux catalogue

Observation externe → RAW versionné → extraction et hashes de champs → transformations → candidat de métadonnée → validation/sélection → projection `work`. Un nouveau RAW ne signifie pas forcément qu'il faut recalculer toutes les descriptions ou changer la projection.

La sélection conserve sa règle et ses entrées. Si un résultat ancien arrive alors qu'une source plus récente existe, il devient consultable dans l'historique mais ne remplace pas automatiquement la sélection actuelle.

#### Flux worker

Le serveur conserve la file. Le worker s'authentifie, annonce handlers et budgets, prend un lease par POST atomique, télécharge un batch borné, traite puis rend le résultat. La finalisation est validée et transactionnelle côté API. Un heartbeat prolonge le lease ; un fencing token invalide les anciens détenteurs.

```mermaid
flowchart TD
  J["Job en attente"] --> L["Lease et jeton d'essai"]
  L --> W["Worker : calcul"]
  W --> V["API : validation du résultat"]
  V --> R["Résultat immuable"]
  R --> P["Sélection et projection"]
  L --> T["Expiration"]
  T --> J
```

#### Production et budget

Le budget total 1 Go inclut OS, API, PostgreSQL, proxy et ordonnanceur. La file reste dans PostgreSQL au départ. Redis, broker, Elasticsearch et service vectoriel séparé ne sont pas des dépendances initiales. L'ordonnanceur fait uniquement des requêtes paginées et de l'I/O bornée.

Une configuration limitée ne suffit pas à garantir ce budget ; valider une charge réaliste dans l'enveloppe cible avant mise en production. Les modèles IA ne sont jamais chargés sur le serveur 1 Go. Un conteneur ou une VM n'ajoute pas de puissance à la machine hôte.

#### Cohérence et transactions

- Projection utilisateur + événement + résultat idempotent : une transaction.
- Claim de job : verrou de ligne et mise à jour conditionnelle, sans calcul sous verrou.
- Publication de résultat + état terminal du job : une transaction.
- Merge d'œuvres : opération auditable avec redirections et mapping des associations ; pas de suppression aveugle.
- Change feed : séquence par utilisateur sérialisée jusqu'au commit, afin qu'un curseur ne saute pas un événement committé tardivement.

Une séquence SQL attribuée avant commit ne constitue pas à elle seule un curseur fiable de lecture concurrente. Le protocole complet est dans `docs/SYNC.md`.

#### Versions et compatibilité

Version d'API dans `/v1`, version de payload des opérations et schémas de jobs indépendantes. Le serveur doit annoncer sa plage de compatibilité client/worker. Déploiement compatible avec la version précédente pendant une fenêtre documentée ; migration SQLite non destructive et sauvegarde locale avant changement risqué.

#### Disponibilité et limites

Sans worker, la consultation et la progression fonctionnent ; les jobs lourds attendent. Sans fournisseur, la bibliothèque locale et les métadonnées connues restent accessibles. Sans API, les clients travaillent hors ligne et gardent l'outbox. Sans réseau, aucune promesse de recherche dans le catalogue distant ni d'actualisation immédiate des sources.

« Actualiser maintenant » signifie prioriser une demande dès que réseau, quotas et workers nécessaires le permettent. La donnée existante reste visible. La production ne dépend pas de la présence permanente du PC personnel.


---

<a id="database"></a>

## docs/DATABASE.md

### Modèle de données

#### Statut et conventions

Schéma conceptuel détaillé, à traduire en migrations après validation de la stack. Les tables futures sont signalées ; il n'est pas nécessaire de créer toutes les tables de RAG au premier jour.

IDs internes : UUID ; séquences/révisions : bigint sérialisé en chaîne JSON pour éviter les conversions numériques imprécises. Horodatages : UTC, PostgreSQL `timestamptz`. Chapitres : `numeric(12,3)` proposé, API décimale en chaîne ; précision à confirmer Q06. Rang de listes initial : entier avec réordonnancement transactionnel ; fractional indexing différé.

`created_at`, `updated_at` et `deleted_at` ne remplacent pas les révisions ou la provenance. Les colonnes essentielles aux filtres/contraintes restent relationnelles. JSONB sert aux payloads versionnés et paramètres variables, pas à dissimuler toutes les relations.

#### Relations principales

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

#### Identité et appareils — MVP

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `app_user` | id, email_normalized, password_hash ou identité externe, created_at, disabled_at | Email unique si auth email choisie |
| `device` | id, user_id, name, platform, last_seen_at, last_device_seq, revoked_at | UUID stable par installation, propriétaire immuable |
| `auth_session` | id, user_id, device_id, refresh_token_hash, family_id, expires_at, revoked_at | Token hash unique ; index expiration |
| `user_sync_state` | user_id, next_revision, minimum_available_revision | Une ligne par utilisateur ; verrou pour ordre de commits |

La session n'est pas un RAW. Token fournisseur chiffré, token refresh de l'application stocké hashé. Les clés de chiffrement restent hors DB.

#### Catalogue canonique — MVP progressif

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

#### Observations, descriptions et covers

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

#### Données brutes et runs — socle dès ingestion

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

#### Bibliothèque et progression — MVP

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

#### Trackers et imports — MVP élargi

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

#### Queue et workers — MVP pipeline

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `worker_identity` | id, credential_hash, capabilities_json, handler_versions_json, limits_json, last_seen_at, revoked_at | Credential dédié ; pas de secrets d'utilisateur |
| `job` | id, kind, payload_schema_version, payload_json, calculation_key, priority, state, available_at, attempt_count, max_attempts, lease_generation, lease_owner_id nullable, lease_expires_at nullable, created_at, accepted_output_id nullable | UNIQUE(calculation_key) pour même calcul/politique ; index state/available_at/priority |
| `job_attempt` | id, job_id, generation, worker_id, started_at, heartbeat_at, ended_at, state, run_id nullable, failure_code nullable | UNIQUE(job_id,generation) ; fencing |
| `job_result_receipt` | job_id, submission_id, attempt_id, payload_hash, response_json, accepted_at | Dédup soumission ; ancien lease rejeté |

`calculation_key` comprend hash d'entrées ordonnées, pipeline/version, config, modèles/prompts/seed et schémas pertinents. Une nouvelle demande volontaire d'expérimentation ajoute un `experiment_id` ; ne pas supprimer une sortie antérieure.

#### Notes et préférences — futur

| Table | Champs principaux | Contraintes / index |
| --- | --- | --- |
| `user_note` | id, user_id, entry_id, kind GLOBAL/POSITION/RANGE, title nullable, content, chapter_start nullable, chapter_end nullable, numbering_scope nullable, spoiler_through nullable, spoiler_scope_state, revision, created_at, updated_at, deleted_at | Une globale active par entrée proposée ; plage cohérente |
| `user_note_revision` | note_id, revision, content, spoiler_scope, operation_id, edited_at, progress_at_edit nullable | Variantes concurrentes conservées |
| `user_list` | id, user_id, name, list_type RANKED/TIERED, context_json, capacity nullable, revision, deleted_at | Capacity positive si définie |
| `user_tier` | id, user_id, list_id, name, color nullable, position, revision, deleted_at | Propriétaire/list cohérents ; position unique active |
| `user_list_item` | id, user_id, list_id, entry_id, tier_id nullable, position, revision, deleted_at | Une entrée active par liste ; tier de la même liste ; rang unique dans conteneur |
| `user_tag` / `entry_user_tag` | propriétaire, label, relation entrée | Tags privés distincts des tags canoniques |

Un tier appartient à une liste, pas uniquement à un utilisateur : plusieurs tier lists peuvent avoir des catégories différentes. Les tops réutilisent `user_list` sans tiers ; pas deux systèmes incohérents de ranking.

#### Recommandations et RAG — futur conditionnel

`dataset_snapshot` : manifest, références exactes/révisions, hash et filtres. `recommendation_run` : user_id, algorithme, snapshot, config, seed, résultats ordonnés, métriques. `recommendation_reason` : facteurs réellement calculés et limitations. `embedding_record` : propriétaire/périmètre, document/version/hash, modèle/hash, dimension, vecteur ou référence, validité. `rag_run` : user_id, question, retrieval_config, références/révisions de chunks, frontière de spoilers, prompt/modèle/paramètres, réponse et contrôles.

N'ajouter ni extension vectorielle ni tous ces modèles avant d'avoir choisi la stratégie et mesuré stockage/mémoire. Le coût des embeddings n'est pas négligeable comme celui de quelques textes.

#### Schéma SQLite client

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

#### Index et performances

Priorités : `library_entry(user_id, reading_status, updated_at, id)`, titres normalisés, IDs externes uniques, change feed par user/révision, jobs éligibles, lignes import par batch/état, notes/listes par propriétaire. Pour la recherche floue serveur, index adaptés à décider après EXPLAIN et benchmark ; ne pas installer une extension pour chaque idée.

Les contraintes d'unicité avec valeurs NULL demandent une stratégie explicite (index partiels, normalisation ou syntaxe appropriée à version DB). Tester les migrations sur DB réelle. Éviter N+1, paginer les historiques et ne pas indexer inutilement tous les payloads JSON.

#### Rétention et taille

Mesurer données, index, WAL, backups et cache séparément. 100 000 œuvres × 3 textes × 1 Ko ≈ 300 Mo de texte brut décimal ; ce n'est pas la taille réelle PostgreSQL. 100 000 œuvres × 3 covers × 200 Ko ≈ 60 Go de fichiers, hors réplication/cache. Historique, JSON, embeddings et index peuvent multiplier le stockage.

Compacter observations répétitives selon politique sans casser la provenance retenue. La suppression de compte efface données privées, notes, runs privés et embeddings associés, tout en laissant le catalogue partagé légalement conservable. Les backups suivent leur propre cycle d'expiration.


---

<a id="api"></a>

## docs/API.md

### Contrats API cibles

#### Statut

Spécification de travail ; aucun endpoint n'est annoncé comme implémenté. Les chemins ci-dessous appartiennent à notre API, pas aux fournisseurs. Ils seront traduits dans `contracts/openapi.yaml` avec schémas exécutables. Les endpoints futurs notes/listes/assistant ne sont pas obligatoires au MVP.

#### Conventions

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

#### Erreur commune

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

#### Identité

| Méthode / chemin | Entrée et sortie | Notes |
| --- | --- | --- |
| POST `/auth/register` | Identifiant/mot de passe si Q05 choisit auth email → compte/session | Validation email et politique exacte à décider |
| POST `/auth/login` | Credentials → access token, refresh token, expires_in | Rate limit et erreurs non énumérantes |
| POST `/auth/refresh` | refresh_token → paire renouvelée | Rotation et détection de réutilisation |
| POST `/auth/logout` | session courante | Révocation |
| GET `/me` | id, préférences, sync compatibility | Jamais password_hash |
| POST `/devices` | nom, platform → device_id | Auth requis ; idempotent |
| GET `/devices` | appareils propres | Pagination |
| DELETE `/devices/{id}` | révocation appareil | Ne supprime pas bibliothèque |
| POST `/account/exports` | format → job privé | Export complet |
| DELETE `/account` | confirmation/session récente selon Q05 | Suppression privée contrôlée |

Récupération mot de passe/email de service dépend de Q05 ; ne pas inventer des mails envoyés sans infrastructure.

#### Catalogue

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

#### Bibliothèque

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

#### Push/pull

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

#### Imports et matching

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

#### Trackers

GET `/tracker/providers` retourne capacités vérifiées. POST `/tracker/accounts/connect` initie le mécanisme autorisé du fournisseur. POST `/tracker/accounts/callback` traite un retour d'auth avec state et contrôle de redirect. Les paramètres exacts suivent l'adaptateur, sans généraliser OAuth à toutes les sources.

GET `/tracker/accounts`, DELETE `/tracker/accounts/{id}`, PATCH `/tracker/accounts/{id}/settings`, POST `/tracker/accounts/{id}/sync`, GET `/tracker/accounts/{id}/runs`. Configuration : directions, champs, politique numérotation et preview initiale. Ne jamais exposer les credentials stockés dans une réponse.

#### Worker interne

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

#### Notes/listes — futur

GET/POST `/library/entries/{id}/notes`, GET/PATCH/DELETE `/notes/{id}`, GET `/notes/{id}/revisions`. Payload : kind, title, content, chapter_start/end, numbering_scope, spoiler_through, spoiler_scope_state, expected_revision/operation_id.

GET/POST `/lists`, GET/PATCH/DELETE `/lists/{id}`, POST `/lists/{id}/tiers`, PATCH/DELETE `/tiers/{id}`, POST `/lists/{id}/items`, POST `/lists/{id}/items/{item_id}/move`, DELETE item. Move utilise tier cible et voisins before/after, pas une liste complète non bornée dans chaque drag/drop. Si capacity atteinte : erreur explicite ou remplacement demandé, jamais suppression automatique du dernier item.

#### Recommandations/assistant — futur

POST `/recommendation-runs` avec contexte/filtres ; GET run et raisons. POST `/assistant/queries` avec œuvre/périmètre/mode anti-spoiler → run ; GET réponse et sources. Streaming facultatif, pas préalable au MVP.

Pas de paramètres utilisateur permettant de désactiver l'isolation ou d'injecter un user_id dans le retrieval. Les réponses indiquent snapshot, version, sources et limitations.

#### Capabilities et compatibilité

GET `/capabilities` : versions supportées, limites batches/fichiers, connecteurs actifs et champs, version schema client requise. GET `/health/live` sans données privées ; GET `/health/ready` confirme la disponibilité minimale DB. Les endpoints d'exploitation détaillés sont protégés.

#### Tests de contrat

Valider JSON Schema/OpenAPI, decimals/NULLs, ordre de feed, erreurs, pagination, isolation, idempotence et lease expiré. Aucun test ne doit appeler un fournisseur réel à chaque commit. Smoke tests fournisseurs séparés, limités et déclenchés volontairement.


---

<a id="sync"></a>

## docs/SYNC.md

### Synchronisation offline-first et trackers

#### Objectif

Conserver une expérience locale immédiate, rendre les changements durables et converger entre appareils sans doubler les effets ni confondre intégration initiale et modification ordinaire. Stratégie détaillée proposée, à acter avant implémentation.

#### Identifiants et horloges

Chaque installation reçoit `device_id`. Chaque modification reçoit UUID `operation_id` et `device_seq` strictement croissant localement, persistés avec la transaction. Le serveur maintient une `revision` strictement croissante par utilisateur pour l'ordre committé du change feed. Chaque entité a sa dernière révision.

Conserver `client_modified_at`, `received_at`, `source_modified_at` quand disponible et `base_revision`. Ces champs ne sont pas synonymes. Horloge physique décalée, timestamp de récupération et vraie date de modification distante doivent être distingués.

Une horloge logique/HLC peut être ajoutée si un prototype démontre son intérêt ; elle n'est pas une preuve de chronologie réelle entre appareils déconnectés. La règle utilisateur « dernière mise à jour » nécessite une politique explicite quand l'ordre réel est inconnaissable.

#### Politique R2 proposée

1. Avant finalisation initiale : MAX des progressions comparables du groupe d'initialisation.
2. Après finalisation, changement causal : une opération construite sur la révision courante remplace le champ concerné, même en baisse.
3. Plusieurs opérations d'un même appareil : respecter `device_seq`, retransmettre les manquantes avant les suivantes pour la même entité. Les opérations distinctes restent absolues.
4. Base ancienne avec champ inchangé depuis cette base : fusion de champs disjoints possible.
5. Même champ modifié concurremment : utiliser une modification source/appareil plus récente seulement si son horodatage/ordre est jugé crédible selon une règle versionnée ; conserver les deux variantes et le motif.
6. Ordre temporel non fiable ou indisponible : conflit visible. Proposition par défaut : conserver l'état serveur et la variante locale, sans perte ni MAX ; l'utilisateur choisit la valeur à publier.

La réception la plus tardive n'est pas automatiquement la modification réelle la plus récente. Si une politique last-received-wins est finalement souhaitée pour simplifier, elle devra être acceptée et documentée comme telle dans une ADR.

#### Initialisation

Une entrée créée manuellement peut être initialisée immédiatement avec sa valeur saisie. Un import initial/connexion initiale crée un groupe explicite qui rassemble les observations comparables avant finalisation. Les entrées sont consultables pendant le matching.

Après finalisation, `initialized_at` ne revient pas à NULL sur chaque sync. Un nouvel import propose un mode explicite : ajouter uniquement, intégration initiale des nouvelles entrées, ou mise à jour des entrées existantes. Pour une ancienne entrée sans timestamp externe fiable, preview et résolution évitent d'écraser une correction volontaire.

Si l'utilisateur modifie une entrée pendant son initialisation, enregistrer l'opération séparément ; après agrégation du baseline, rejouer sa modification comme une modification ultérieure. Ne pas la remplacer avec un MAX arrivé tardivement.

#### Écriture locale

Transaction SQLite :

- Validation métier.
- Lecture de la projection/base serveur.
- Attribution séquence appareil et UUID.
- Écriture de la projection optimiste.
- Insertion d'une opération immutable dans l'outbox.
- Commit puis notification UI.

Une erreur de disque ne produit pas un succès visuel mensonger. L'outbox conserve payload, version, hash, essais et prochain retry. L'utilisateur peut consulter les changements en attente.

#### Push

Client envoie un batch borné à `POST /v1/sync/push`. Le serveur authentifie propriétaire/appareil, contrôle schéma, déduplique l'ID et son hash puis applique chaque opération dans l'ordre requis. Accusé par opération : `APPLIED`, `DUPLICATE`, `CONFLICT`, `REJECTED` ou `RETRY_LATER`.

Une réponse partielle ne permet de supprimer que les opérations définitivement acquittées. Un timeout conserve tout ce dont l'accusé est inconnu. Même `operation_id` renvoyé ; ne pas créer un nouvel UUID à chaque retry.

Un conflit acquitté peut sortir de la file de transport mais doit rester durable dans la table de conflits et ses variantes. `RETRY_LATER` conserve l'opération dans l'outbox. Une opération rejetée requiert correction ou action visible, pas une boucle infinie.

#### Pull et curseur

`GET /v1/sync/pull?cursor=...&limit=...` retourne uniquement les changements du compte authentifié, tombstones incluses. Le curseur est opaque et lié au propriétaire/schema. Le client applique page + checkpoint dans une transaction.

Garantie nécessaire : aucun événement committé tardivement avec révision inférieure au checkpoint déjà donné. Proposition simple : verrou `user_sync_state` tenu jusqu'au commit de la mutation, attribution d'une révision contiguë à chaque événement, état + événement atomiques. Les mutations d'un même utilisateur sont donc sérialisées brièvement.

Ne pas utiliser un `BIGSERIAL` global attribué avant commit comme unique garantie : deux transactions pourraient committer dans l'ordre inverse. Aucun calcul lourd ou appel HTTP n'a lieu sous ce verrou.

#### Bootstrap d'un appareil

Créer un snapshot cohérent à révision R, retourner un manifest/token et des pages reproductibles à cette révision, puis pull des événements > R. La pagination ne doit pas mélanger un inventaire ancien et des pages fraîches.

Proposition MVP : snapshot durable de références et projections privées bornées, produit par batch et expiration. 10 000 entrées n'impliquent pas une transaction HTTP longue sur toutes les métadonnées. Évaluer mémoire et coût disque. Alternative à acter : MVCC serveur avec session bornée ; éviter les transactions longues ouvertes pendant les interruptions du mobile.

#### Outbox et projection serveur

Au pull, mettre à jour la projection serveur de base et rejouer les opérations locales non acquittées pour l'affichage. Les notes/rangs concurrents n'utilisent pas une réécriture aveugle de l'objet complet. Un conflit doit afficher ce qui diffère et préserver la saisie locale.

#### Suppressions

Une suppression crée un tombstone versionné ; ne pas retirer immédiatement toute preuve d'existence. Un appareil offline avec base ancienne ne recrée pas silencieusement l'entrée supprimée. Une restauration est une opération explicite plus récente.

Après expiration de rétention du feed/tombstones, retourner `CURSOR_EXPIRED` et imposer bootstrap. Avant ce bootstrap, conserver l'outbox ; confronter les opérations locales au nouvel état, sans ressusciter automatiquement des objets absents.

#### Trackers

Un adaptateur déclare `catalog_read`, `list_read`, `progress_write`, `status_write`, `remote_modified_at`, `remote_revision`, conventions de pagination et numérotation. L'application ne prétend pas que MangaDex, AniList et MangaUpdates offrent les mêmes possibilités.

Cycle entrant : récupérer page → préserver observation utile → comparer au dernier état distant observé → ignorer si inchangé → vérifier binding/numérotation → intégrer baseline initial ou opération ordinaire → enregistrer résultat et checkpoint distant.

Cycle sortant : sélectionner état personnel approuvé → vérifier capacité/scope/binding → appeler tracker → enregistrer état exporté et token d'origine → confirmer par réponse ou prochaine lecture. En cas de timeout d'écriture distante, vérifier l'état avant retry lorsque le fournisseur n'offre pas de clé idempotente.

#### Anti-boucle

Conserver `last_seen_remote_hash`, `last_exported_hash`, `last_exported_operation_id` et révision distante si disponible. Un état identique à la dernière exportation est un écho, pas une nouvelle modification utilisateur. La date de fetch ne rend jamais une valeur « plus récente ».

Une source sans date/révision de modification ne permet pas de garantir last-modified-wins entre tracker et client offline. Dans ce cas, utiliser baseline observée et résolution explicite en concurrence. Ne pas promettre une propriété que l'API ne permet pas de connaître.

#### Credentials et reconnexion

401/token expiré suspend le connecteur, sans bloquer sync entre appareils. Révoquer/renouveler avec stockage sécurisé et message lisible. Déconnecter un tracker conserve bibliothèque et historique importé, retire credentials et futures écritures.

#### Batches et retry

Valeurs initiales proposées : 100 opérations push, 200 événements pull ; adapter après mesure. Backoff exponentiel plafonné avec jitter pour transport ; respecter `Retry-After`. La reprise ne supprime jamais des opérations non acquittées. Séparer erreur permanente de schéma/droits et indisponibilité transitoire.

#### Notes et listes futures

Notes : révisions complètes et variantes concurrentes ; pas de concaténation automatique de textes incompatibles. Déplacements de listes : opération `move` avec voisin avant/après, base_revision et conteneur ; serveur calcule les positions sous transaction. Déplacements concurrents incompatibles d'un même item → conflit explicable. Pas de CRDT introduit sans besoin réel.

#### Cas obligatoires

| Cas | Attendu |
| --- | --- |
| Réponse perdue après commit | Même opération réessayée → même résultat |
| 80 → 20 puis sync | 20 préservé |
| Téléphone très en avance | Date non fiable ne gagne pas sans contrôle |
| PC et téléphone modifient le même chapitre offline | Règle temporelle documentée ou conflit préservé |
| Écho du tracker à 80 après correction à 20 | Ignoré si identifiable comme écho, sinon revue |
| Appareil ancien revient après suppression | Tombstone ou bootstrap, pas de recréation automatique |
| Import initial tardif après correction | Baseline agrégée puis correction rejouée |
| Deux transactions serveur concurrentes | Curseur n'omet aucun commit |


---

<a id="import-export"></a>

## docs/IMPORT_EXPORT.md

### Import, export et migration des données personnelles

#### Besoin

Un CSV peut ne contenir que titre et chapitre. Aucune description n'est exigée pour créer une entrée personnelle. Importer 10 000 lignes doit se faire sans immobiliser l'application ni perdre les lignes qui restent ambiguës.

#### Format cible

```csv
title;chapter;reading_status;source;external_id;work_id;chapter_label;numbering_scope
Solo Leveling;73;READING;;;;;default
Titre alternatif;12.5;PAUSED;;;;;default
Œuvre inconnue;;PLANNED;;;;Prologue;edition-a
```

`title` requis en l'absence d'ID résolvable ; `chapter` facultatif et décimal exact non négatif. Les autres champs sont facultatifs. Le fichier minimal `title;chapter` est accepté. `work_id` ne fait autorité que s'il est validé dans ce serveur/catalogue, pas s'il vient d'une instance inconnue.

#### Détection et mapping

UTF-8 préféré ; BOM UTF-8 accepté. Proposer séparateur `;`, `,` ou tabulation selon parsing, puis afficher preview. CSV avec quotes, séparateur dans titre et retours ligne dans un champ correctement gérés par un parser CSV, jamais split ligne par ligne naïf.

Mapping de colonnes configurable (`titre`, `name`, `manga`, `chapitre`, `progress`, etc.) et conservé par import. Encodage incertain : afficher aperçu et demander mapping/encodage plutôt que remplacer silencieusement tous les accents par `�`.

Une virgule décimale n'est convertie que dans une colonne numérique et après résolution du séparateur. Ne pas traiter `12,5` comme deux champs valides. Les noms de sources sont mappés à leurs clés enregistrées.

#### Validation par ligne

États : `PARSED`, `VALIDATED`, `INVALID`, `MATCH_PENDING`, `NEEDS_REVIEW`, `APPLIED`, `SKIPPED`, `FAILED_RETRYABLE`. Chaque ligne porte son numéro et son payload original privé.

Erreurs précises : titre/ID absent, progression invalide, statut inconnu, ID mal formé, source non supportée, numérotation incompatible, ligne trop longue, colonnes inattendues. Une erreur n'arrête pas toutes les autres lignes si le format global reste parseable.

Ne pas traduire un champ vide en zéro. Les champs supplémentaires peuvent être conservés dans le payload d'import privé ou explicitement ignorés avec avertissement de preview, pas injectés dans le catalogue partagé.

#### Pipeline

1. Calcul hash du fichier et attribution import_id.
2. Parsing borné/streaming ; stockage des lignes originales.
3. Normalisation versionnée, validation et preview.
4. Choix de mode et confirmation de l'utilisateur.
5. Création/association d'entrées personnelles et jobs de matching.
6. Rapprochement progressif via IDs, titres alternatifs et autres critères disponibles.
7. Initialisation MAX uniquement pour les nouvelles entrées du groupe comparable.
8. Résolution des cas ambigus, export du bilan.

L'import n'a pas besoin de télécharger toutes les couvertures. Une entrée provisoire immédiatement consultable évite d'attendre le matching massif.

#### Modes proposés

| Mode | Nouvelles entrées | Entrées existantes |
| --- | --- | --- |
| `ADD_ONLY` | Ajout/initialisation | Pas de modification, ligne signalée |
| `INITIAL_LOAD` | Baseline groupée et MAX comparable | Ne réinitialise pas une entrée déjà active |
| `UPDATE_EXISTING` | Ajout permis selon réglage | Mise à jour avec ordre/provenance ; preview de conflit |

`INITIAL_LOAD` concerne la première intégration réelle, pas un bouton permettant de réappliquer MAX après chaque correction. Pour un CSV sans timestamp importé après création de la bibliothèque, les changements sont un choix d'import courant explicitement confirmé, pas des modifications historiquement « nouvelles » présumées.

#### Doublons

Même ligne dans un import : tracer occurrence et skip/agrégation, pas effacer sa présence du bilan. Même external_id valide : même candidat, sauf contradiction de preuve à revoir. Même titre normalisé : candidats possibles, jamais preuve de doublon à lui seul.

Plusieurs lignes correspondant à la même nouvelle entrée dans le même groupe initial : MAX si progression comparable, sinon revue. Deux titres homonymes restent deux entrées provisoires tant que le rapprochement n'est pas prouvé.

#### Idempotence et reprise

Clé de ligne `(import_id, row_number)` ; mutations associées à des operation_id stables dérivées ou enregistrées. Les checkpoints n'avancent qu'après commit du batch. Chaque phase se reprend sur les états persistés.

Le hash du fichier aide à proposer la reprise d'un import déjà réalisé ; il n'interdit pas un réimport volontaire avec un nouveau mapping/mode. Calcul key inclut version parser/normalizer/config. Batch initial proposé : 100–500 lignes suivant taille, sans promesse de performance avant mesure.

#### Annulation

Annuler arrête les futurs batches/jobs de cet import. Les lignes déjà appliquées restent et leur nombre est affiché. Un undo complet éventuel doit respecter modifications utilisateur postérieures et références ajoutées ; ne pas faire un DELETE global sur le fichier comme si rien d'autre n'avait changé.

#### Bilan exact

Compteurs de phase et nombre de lignes uniques : total = appliquées + ignorées + invalides + en attente/revue + erreurs, avec partitions documentées pour éviter de compter la même ligne deux fois. Afficher pour chaque erreur motif et action possible. Conserver les 10 000 lignes à la fin, y compris celles sans œuvre canonique.

#### Export CSV

Inclure titre affiché, titres/IDs utiles, progression exacte, label/scope, statut de lecture, date et version format. UTF-8 et quotes correctes. La sortie « tableur » doit neutraliser le risque d'interprétation comme formule des cellules commençant par `=`, `+`, `-` ou `@` sans corrompre le titre original ; convention d'échappement réversible documentée. Un export de données machine peut garder les valeurs exactes avec avertissement approprié au format, ou utiliser JSON.

#### Export complet structuré

Archive personnelle proposée : `manifest.json`, `library.jsonl`, `notes.jsonl`, `lists.jsonl`, `history.jsonl` suivant disponibilité. Manifest : schema_version, exported_at, compte/pseudonyme, compteurs, fichiers et SHA-256. Ne pas exporter tokens, mots de passe, secrets worker ni données d'autres comptes.

Un export personnel n'est pas une sauvegarde complète du catalogue/serveur. Il suffit à restaurer les données privées en recréant les bindings utiles, avec rapport des IDs canoniques inconnus.

#### Tests essentiels

BOM, accents, CSV quoté multiline, séparateur dans titre, chapitre fractionnaire/vide, encodage douteux, doublons homonymes, arrêt après batch committé, reprise fichier identique, nouveau mapping, 10 000 lignes et export/réimport. Tester aussi fichier malveillant trop grand et champs excessifs sans charger tout en mémoire.


---

<a id="matching"></a>

## docs/MATCHING.md

### Rapprochement des œuvres et correction des associations

#### Objectif

Associer titres/IDs externes et imports privés à une œuvre canonique avec preuves et version, tout en limitant les mauvaises fusions. L'import doit continuer pendant que certaines lignes attendent une résolution.

#### Niveaux d'identité

1. ID canonique de notre catalogue, interne et stable.
2. `(source, external_id)` unique dans un fournisseur.
3. Identité de ligne import ou entrée personnelle provisoire.

Un ID d'un fournisseur n'est pas unique entre fournisseurs. Les liens croisés donnés par une source constituent une preuve forte mais restent validés : format/source, œuvre cible, contradictions et provenance.

#### Recherche de candidats

D'abord bindings existants et IDs fiables, puis titres principaux/alternatifs normalisés. Ne pas comparer toutes les paires de 500 000 œuvres. Index par normalisation, langue, type, année et auteurs disponibles ; retrieval borné de candidats puis scoring.

Dans un CSV titre+chapitre, le chapitre n'est pas une preuve d'identité. Auteur/année/description manquants restent inconnus ; ne pas leur attribuer un score zéro qui punirait toutes les données incomplètes, ni un score un qui donnerait une fausse confiance.

#### Normalisation

Conserver titre original. Produire une forme NFC, casse normalisée, espaces réduits et une forme de recherche éventuellement sans accents. Ponctuation et translittération contrôlées et versionnées. Les suffixes numériques, « Part 2 », « season », « remake » ou « novel » sont des indices distinctifs, pas du bruit à supprimer systématiquement.

Journaliser normalizer_version/config. Des titres différents peuvent converger vers la même forme ; cette collision génère des candidats, pas une union d'identités.

#### Caractéristiques proposées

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

#### Score et confiance

Commencer par score de ranking, features connues et marge entre meilleur/deuxième candidat. Un score `0.982` n'est pas une probabilité de 98,2 % sans calibration sur jeu étiqueté.

Sauvegarder features, valeurs manquantes, contributions, poids, candidats considérés, version et snapshot. Une note de « qualité » est également une heuristique tant qu'elle n'est pas validée. L'UI peut dire « correspondance forte à vérifier », pas « 99 % certain » sans preuve.

#### Décisions

`AUTO_MATCHED` : uniquement après précision mesurée et absence de contradiction. `NEEDS_REVIEW` : candidats plausibles proches, données insuffisantes ou conflit. `MANUAL_MATCHED` : choix explicite. `UNMATCHED` : aucune preuve suffisante ; entrée provisoire conservée. `REJECTED` : candidat refusé enregistré pour ne pas le reproposer en boucle.

Une résolution manuelle par utilisateur affecte son association ; elle ne lui permet pas de fusionner sans contrôle tout le catalogue global. Une correction globale nécessite une procédure technique auditée et un plan de déplacement.

#### UI de revue

Comparer titre, type, auteurs, année, source et cover utile, avec raisons. Actions : sélectionner, aucun de ces candidats, garder provisoire, chercher autrement, revoir plus tard. Ne pas obliger à résoudre 10 000 lignes avant d'utiliser l'app. Filtrer les rares cas nécessitant attention.

#### Fusions et divisions

Association d'une source à une œuvre et fusion de deux œuvres canoniques sont des opérations distinctes. Une fusion crée audit et redirection ; maintenir les IDs externes et permettre de reconstruire les associations précédentes.

Pour un utilisateur possédant les deux œuvres fusionnées : conserver toutes les notes et décisions ; progression ne prend pas automatiquement MAX si les entrées avaient déjà des modifications ordinaires. Présenter conflit ou appliquer une règle validée avec historique. Listes/tops n'ont pas d'items duplicatifs silencieusement supprimés.

Une erreur révélée plus tard doit permettre détacher une SourceWork et réassocier les entrées concernées. Conserver mapping avant/après, raison et révisions. La division peut demander une revue si les données mélangées ne sont plus attribuables avec certitude.

#### Évaluation

Construire jeu synthétique et étiqueté avec homonymes, variantes romaji, accents, suites, adaptations, années erronées, IDs croisés, CSV minimal et langues multiples. Mesurer précision auto-match, taux de mauvaise fusion, recall candidates, taux de revue et temps par 10 000 lignes. Privilégier précision élevée pour publication automatique ; l'absence de match est moins coûteuse qu'une mauvaise fusion.

Les sorties de test gardent commit/config/seed/snapshot. Une amélioration de recall ne suffit pas si les faux positifs augmentent. Échantillonner les décisions auto-match pour audit, sans transformer l'utilisateur en annotateur permanent.


---

<a id="data-pipeline"></a>

## docs/DATA_PIPELINE.md

### Pipeline de données et reproductibilité

#### Chaîne cible

Source → observation de fetch → RAW immuable → extraction → traitement versionné → résultat validé → sélection → projection catalogue → client. Les transformations peuvent s'exécuter sur une machine externe ; les références/hashes relient toutes les étapes au serveur.

#### Exemple complet

1. Le serveur récupère `SourceWork` chez MangaDex, si connecteur activé.
2. Archive les octets utiles de réponse, source/external ID, version schema, fetched_at et SHA-256.
3. Extraction versionnée de `description.fr` et de son hash, distinct de celui de popularité/cover.
4. Crée un job pour `description-cleaner 1.0.0` avec entrée immutable et config identifiée.
5. PC worker prend le lease, vérifie le hash puis traite localement.
6. Rend texte, diagnostic, manifest et hash ; l'API recalcule/valide.
7. Une règle de sélection choisit ou refuse le candidat pour français ; aucune publication automatique aveugle.
8. La fiche expose description actuelle et références de provenance.

Le même procédé marche sur VPS, VM ou conteneur ; aucune identité ne dépend de `C:\Users\...` ou de l'OS.

#### RAW et observations

RAW catalogue contient des métadonnées autorisées, pas l'enveloppe d'auth/token. Si l'archivage exact d'une réponse authentifiée expose des secrets, séparer/supprimer l'enveloppe sensible avant constitution du snapshot et enregistrer la règle de redaction. Ne pas promettre que les octets secrets sont archivés « pour reproductibilité ».

`raw_hash` est hash des octets archivés ; `semantic_hash` peut être hash d'une projection stable qui exclut champs volatils. La version de cette projection est enregistrée. Les champs extraits ont leurs propres hashes. Les timeouts, 429 et HTML d'erreur ne deviennent pas des descriptions d'œuvre.

Même contenu refetché : nouvelle observation, `last_checked_at` avance, pas besoin de nouveau snapshot volumineux. Contenu modifié : nouvelle version source. Ancien contenu revenant : observation nouvelle reliée à snapshot identique existant.

#### Hashing stable

SHA-256 pour intégrité et déduplication de contenu, pas pour affirmer sa vérité. Définir octets UTF-8, retours ligne, encodage et version de serialization. Pour manifests JSON : adopter un codec canonique documenté et testé, sans dépendre de l'ordre implicite d'un dictionnaire ou du format de float d'un langage.

Éviter les floats dans identités ; decimals en chaînes. Hash d'input composite inclut ordre/rôle des entrées, hashes de contenu, schema/extraction version. Deux descriptions identiques provenant de sources différentes gardent leurs liens de provenance ; le stockage peut être dédupliqué sans confondre les observations.

#### Nettoyage à niveaux

##### Niveau 1 : déterministe

Parser HTML/Markdown selon format source, normaliser espaces, supprimer balises/scripts et blocs clairement identifiés. `(Source: ...)`, listes de liens et marqueurs `Official English:` sont analysés par règles source, pas une regex supprimant tout après un mot.

Un marqueur peut introduire une vraie description utile ; le supprimer ne signifie pas jeter le texte suivant. Conserver segments et raisons de suppression dans le résultat de nettoyage si cela aide le diagnostic. Test sur synopsis contenant des parenthèses légitimes.

##### Niveau 2 : heuristiques

Longueur utile, langue probable, proportion d'URLs, duplications, segments promotionnels et conflits. Retourner composants de qualité et avertissements. Une description courte n'est pas automatiquement mauvaise. Détection de langue incertaine n'autorise pas une traduction non demandée.

##### Niveau 3 : LLM facultatif

Seulement pour les cas ambigus/utilement enrichis sur la machine externe ou service choisi. Consigne de nettoyage conservatif sans ajout ; schéma de sortie, trace des segments sources et validation. Une synthèse de plusieurs sources doit gérer leurs contradictions explicitement.

LLM n'est pas obligatoire au pipeline initial. Sur i5 CPU/16 Go, ne pas promettre des milliers de textes générés par heure ; modèle et débit doivent être benchmarkés. Texte nettoyé et texte généré restent des catégories différentes.

#### Manifest de run

```json
{
  "manifest_schema_version": 1,
  "pipeline": {"name": "description-cleaner", "version": "1.0.0"},
  "code_commit": "commit-example",
  "config_hash": "sha256-example",
  "inputs": [{"ref": "raw-example", "field": "description.fr", "hash": "sha256-example"}],
  "runtime": {"os": "Windows", "architecture": "x64", "dependencies_lock_hash": "sha256-example"},
  "model": null,
  "prompt_hash": null,
  "parameters": {},
  "seed": null,
  "determinism_level": "EXACT",
  "outputs": [{"kind": "CLEAN_DESCRIPTION", "hash": "sha256-example"}]
}
```

Les valeurs d'exemple ne sont pas des hashes réels. Le manifest final conserve versions du parser/tokenizer/bibliothèques pertinentes, poids du modèle ou ID exact fournisseur, prompt/template complet immuable, paramètres de génération, dimension embeddings, preprocessing, environnement et restrictions connues. Un alias de modèle mutable n'est pas une version exacte.

#### Trois niveaux de reproductibilité

| Niveau | Garantie visée | Exemple |
| --- | --- | --- |
| `EXACT` | Mêmes bytes de sortie avec environnement défini | Normalisation déterministe |
| `TOLERANCE` | Résultats proches selon tolérance documentée | Certains calculs float/embeddings |
| `TRACE_ONLY` | Entrée/sortie originales et contexte conservés ; pas de replay exact promis | LLM distant version/infrastructure non figées |

Seed, température 0 et commit ne suffisent pas toujours. Enregistrer la sortie originale donne un diagnostic fidèle même quand l'exécution future diffère. Les seeds de retry réseau servent à tester un scénario, pas à définir le contenu du résultat métier.

#### Identité de calcul et essais

`calculation_key` inclut inputs ordonnés, pipeline/version, config, schémas, modèle/prompt/paramètres/seed applicables. Un job réessayé garde cette identité ; chaque tentative a un run distinct. Une seule sortie acceptée est publiée pour ce job. En mode non déterministe, deux essais différents ne violent pas l'idempotence de publication.

Ne pas imposer UNIQUE(input_hash,pipeline_version) à tous les runs : cela effacerait les essais, configs ou seeds distincts. Une expérience volontaire ajoute experiment_id/replicate_index et conserve ses sorties.

#### Validation à la réception

Vérifier lease, version attendue, références d'entrée, contenu/hash, longueur, langue annoncée, schéma et contrôles métier. Un worker n'est pas l'autorité canonique et ne peut pas désigner une entrée arbitraire à modifier.

Sortie rejetée : conserver diagnostic/run sous rétention adaptée, aucune projection changée. Une sortie valide techniquement peut rester non sélectionnée si source/qualité/information plus récente la rend moins appropriée.

#### Sélection et conflits de métadonnées

Préférer source autorisée, langue demandée, contenu propre, provenance complète et fraîcheur pertinente. Les priorités ne sont pas des vérités universelles ; enregistrer règle, candidats et raisons. Pour descriptions initiales, sélectionner une source nettoyée avant de construire une synthèse coûteuse.

Vérifier que la version RAW utilisée correspond à celle attendue au moment de sélectionner. Résultat calculé sur V1 arrivé après V2 : archive V1, pas d'écrasement automatique. Une décision manuelle peut choisir V1 explicitement avec motif.

#### Reprocessing et backfill

Nouvelle règle/code/config → version nouvelle → rechercher entrées dont la transformation correspondante manque ou est invalidée. Ne pas dépendre uniquement de « RAW a changé ». Nouveau modèle embeddings invalide vecteurs correspondants, pas notes sources.

Backfill par batches, progrès persisté, essais bornés, dry-run/rapport avant bascule de sélection. Comparer différences et échantillon qualité sur mêmes snapshots. Bascule version de sélection réversible.

#### Rafraîchissement

Scheduler priorise demandes utilisateur, œuvres suivies/consultées, publication en cours et groupes réellement périmés. Les TTL sont config proposée, pas garantie métier ; choisir après mesures et capacités source. Description, covers et sorties peuvent avoir des TTL distincts si le fournisseur permet des appels distincts ; sinon ne pas prétendre économiser l'appel complet.

Pas de polling complet permanent. Dedup job actif, cooldown anti-spam, `Retry-After`, quotas partagés et backoff. Une consultation d'œuvre ancienne déclenche refresh en arrière-plan ; le bouton accélère cette demande sans bypass de limites.

#### Artefacts et stockage

Cataloguer manifests, code/config/prompts récupérables, résultats originaux et snapshots utiles. Export d'un paquet de replay possible : manifest, inputs, outputs, lockfile, checksums ; exclure credentials et données privées non autorisées. Préférer hashes et références à dupliquer chaque texte dans dix tables.

#### Mesures

Par pipeline/version : nombre traité, erreurs/rejets, changements utiles, duplication évitée, temps CPU/mur, pic RAM, taille input/output et coût externe. Par source : dernier succès, erreur, quota et fraîcheur. Toute métrique de qualité cite fixture et méthode, pas seulement un joli pourcentage.


---

<a id="worker"></a>

## docs/WORKER.md

### Worker autonome et portable

#### Contrat d'usage

Après une configuration initiale — URL serveur, credential dédié, limites — l'utilisateur lance un programme. Le programme s'authentifie, déclare ce qu'il sait traiter, prend des jobs compatibles, télécharge les entrées, calcule, renvoie des résultats traçables et recommence. Aucun tri manuel de fichiers requis à chaque session.

L'exemple de machine est Windows avec i5 quatre cœurs vers 3 GHz et 16 Go RAM. Le rôle logique reste identique sur VPS, VM, conteneur ou machine Linux. Les ressources annoncées ne signifient pas que la machine peut traiter n'importe quel modèle.

#### Packaging proposé

Hôte worker .NET autonome, distribution Windows x64 sous forme d'exécutable ou dossier self-contained. Linux en publication distincte ; une unique `.exe` ne s'exécute pas nativement partout. Docker facultatif et non imposé pour un PC Windows. Modules IA lourds peuvent être processus/outils spécialisés avec dépendances et versions explicitement gérées.

Langage et format précis restent Q15. Une option d'installation au démarrage peut venir plus tard ; le MVP demande seulement lancement puis autonomie. Les mises à jour ne téléchargent pas du code arbitraire ordonné par le serveur.

#### Configuration proposée

```json
{
  "server_url": "https://api.example.invalid",
  "worker_name": "pc-windows",
  "credential_reference": "secure-store:worker-token",
  "limits": {
    "max_parallel_jobs": 1,
    "max_memory_mb": 4096,
    "target_cpu_percent": 70,
    "max_input_batch_bytes": 4194304
  },
  "polling": {"idle_initial_seconds": 5, "idle_max_seconds": 60},
  "handlers": ["NORMALIZE_METADATA", "CLEAN_DESCRIPTION", "MATCH_WORK"]
}
```

Ce sont des valeurs initiales proposées, pas une promesse de limite CPU dure. Commencer à 4 Go réservables sur une machine 16 Go laisse une marge ; l'utilisateur peut ajuster après mesure. Le CPU est un objectif d'ordonnancement ; imposer un quota strict cross-platform nécessite des mécanismes OS/conteneur adaptés.

Credential hors configuration lisible si possible ; stockage sécurisé plateforme ou secret injection. Logs sans token. Certificat HTTPS vérifié ; pas de mode acceptant tous les certificats en production.

#### Déclaration des capacités

Programme/version, plateforme/architecture, versions des handlers et schémas, limites configurées, mémoire actuellement disponible, GPU réellement détecté et modèles installés. Le worker n'annonce `LOCAL_LLM`/`EMBEDDING` que si handler et artefact sont présents et compatibles.

Le serveur peut refuser un job trop lourd, une version incompatible ou une identité révoquée. Une déclaration de 16 Go ne réserve pas ces 16 Go au worker. Une augmentation de batch n'est pas une autorisation à dépasser le budget.

#### Cycle normal

1. Charger config, vérifier credentials et handlers.
2. Register/heartbeat machine et compatibilité.
3. Claim POST d'un nombre de jobs ≤ capacité libre.
4. Vérifier manifest et télécharger batch d'entrées borné.
5. Vérifier hash ; démarrer un run/tentative identifié.
6. Exécuter handler avec métriques et checkpoints utiles.
7. Renouveler lease indépendamment du thread de calcul.
8. Envoyer résultat complet et metadata ; attendre reçu idempotent.
9. Libérer ressources, mettre bilan à jour, prendre le job suivant.

Pas de travail : backoff idle plafonné avec jitter. Une attente n'interrompt pas le bouton arrêter. Des clients utilisateurs ne doivent pas obtenir le credential technique du worker.

#### Queue et états

```mermaid
stateDiagram-v2
  [*] --> PENDING
  PENDING --> LEASED: claim atomique
  LEASED --> RUNNING: démarrage confirmé
  RUNNING --> SUCCEEDED: sortie validée
  LEASED --> PENDING: lease expiré
  RUNNING --> PENDING: lease expiré
  RUNNING --> FAILED: erreur essai
  FAILED --> PENDING: retry autorisé
  FAILED --> DEAD_LETTER: permanent ou essais épuisés
  PENDING --> CANCELLED: annulation
  SUCCEEDED --> [*]
```

Le run/tentative possède aussi son état ; l'expiration d'un job ne supprime pas la tentative précédente. `FAILED` peut être une transition intermédiaire brève avant disponibilité future, mais reste mesurable.

#### Lease et fencing

Claim transactionnel : verrouiller un job éligible (`FOR UPDATE SKIP LOCKED` est une possibilité PostgreSQL), vérifier disponibilité, incrémenter `lease_generation`, créer attempt_id, fixer owner et expires_at puis commit. Deux workers ne possèdent pas la même génération.

Valeurs proposées pour prototype : lease 120 s, heartbeat 30 s ; adaptables selon latence et durée du calcul. L'API utilise l'heure serveur. Heartbeat/result requièrent job_id, attempt_id, génération et token secret. Chaque prolongation vérifie que la tentative est encore propriétaire et non expirée.

Si lease perdu, le worker cesse la publication ; peut conserver un artefact diagnostic local mais ne l'applique pas. Un résultat de génération 2 après nouveau claim génération 3 → `STALE_LEASE`. Le job peut être recalculé ; sa finalisation idempotente évite deux sorties publiées.

#### Longs calculs et arrêt du PC

Un calcul sans checkpoint peut être recommencé après arrêt ; la file garantit reprise du job, pas reprise exacte au milieu d'une opération GPU. Pour de gros batches, découper en jobs modestes et/ou checkpoints durables versionnés afin de limiter le travail perdu.

Arrêt gracieux : ne plus réclamer, finir le job dans un délai choisi ou l'abandonner, envoyer release si réseau présent. Arrêt brutal : aucune release nécessaire ; serveur reprend après timeout. Ne pas considérer toutes les lignes d'un batch finies si la réponse n'a pas été reçue.

#### Retry et erreurs

Transport, 429 et panne temporaire : retry avec backoff et `Retry-After`. Schéma incompatible, entrée corrompue, permission refusée ou modèle manquant : erreur permanente/compatibilité, pas dix recalculs coûteux identiques. OOM : réduire concurrence/batch, libérer modèle puis reporter ; ne pas faire tomber toute l'API.

Nombre d'essais borné/configuré ; dead-letter avec diagnostic et action de requeue après correction. Le payload du job et sa calculation_key restent inchangés tant que l'essai prétend être le même calcul.

#### Idempotence de soumission

Une tentative crée un submission_id stable ; timeout à l'envoi → renvoyer même ID/body. L'API retourne le reçu original si déjà accepté. Elle valide hash et schéma côté serveur. Un autre résultat d'une nouvelle tentative peut être archivé distinctement ; seul le détenteur valide peut finaliser.

Les sorties IA non déterministes ne sont pas forcées à être identiques par la clé d'idempotence. La clé gouverne publication et identity ; le manifest expose le vrai niveau de reproductibilité.

#### Gestion des ressources

Commencer avec un job parallèle et batches statiques bornés. Mesurer CPU, RAM RSS, mémoire libre système, durée/élément et taille réelle des entrées. Adaptation future : augmenter progressivement tant que marge suffisante, diminuer rapidement si pressure/latence et ne pas changer les paramètres sémantiques du calcul sans nouvelle config.

Plafonner également téléchargement, taille des sorties et cache disque. Les modèles peuvent prendre toute la RAM même pour un petit batch ; estimation modèle+runtime avant chargement. Ne pas démarrer LLM/embeddings CPU si handler absent ou machine incompatible.

#### Limites de sécurité

Pas d'exécution de scripts arbitraires dans les jobs. Catalogue de handlers explicitement installés. Les commandes auxiliaires sont construites sans interpolation de texte source dans shell. URL d'inputs uniquement API/stockage autorisé avec TLS ; références/path sans traversal. Les workers ne reçoivent pas par défaut les credentials trackers d'utilisateurs.

Les jobs privés futurs ont propriétaire et scope dédiés ; le PC externe devient alors un traitement de données privées explicitement autorisé. Les jobs catalogue initiaux ne requièrent aucune note utilisateur.

#### Bilan de session

Exposer jobs pris/réussis/rejetés/en échec, temps, version handlers, pic RAM, résultats acceptés, reprises et cas en revue. Un nombre « œuvres enrichies » compte œuvres uniques changées, pas tout run exécuté. Les chiffres d'exemples de conversation ne sont pas des objectifs garantis.

#### Validation Windows

Tester lancement autonome sans SDK installé si publication self-contained, config initiale, credentials expirés, firewall/réseau coupé, arrêt du processus, redémarrage PC, chemin contenant espaces, logs rotation, permissions fichiers et mémoire limitée. Les tests unitaires cross-platform ne remplacent pas ce smoke test.


---

<a id="ux"></a>

## docs/UX.md

### Interface, parcours et états dégradés

#### Principes

Bibliothèque personnelle au centre ; interface rapide, orientée lecture et reprise. Afficher la donnée locale immédiatement. L'état de synchronisation ne doit pas masquer les titres ou bloquer une saisie. Prévoir Windows, Android, clavier, tactile et lecteur d'écran dès les composants communs.

Aucun design Figma spécifique n'a été fourni pour ce projet dans cette livraison. Ne pas réutiliser le Figma de gestion de candidatures en présumant qu'il concerne cette application.

#### Navigation proposée

Bibliothèque, recherche/ajout, import, synchronisation et réglages. Notes et listes deviennent des sections après leur livraison ; éviter d'afficher des boutons IA inactifs pendant des mois. Windows : panneau/navigation adaptés au large écran ; Android : barre basse ou drawer limité et fiche dédiée.

#### Écran bibliothèque

Cartes ou lignes compactes : titre, type, statut de lecture, progression et cover miniature facultative. Recherche locale, filtres type/état/genres/tags disponibles, tri titre/récence. Dernier choix conservé. 10 000 entrées par virtualisation/pagination, thumbnails demandées seulement pour éléments proches du viewport.

Actions courantes : ouvrir, +1/−1, saisir chapitre, changer statut, retirer. Confirmer les actions risquant de perdre une note privée ; une simple progression réversible n'a pas besoin de popup à chaque clic. Accessibilité clavier pour sélectionner et éditer.

Badge « à synchroniser » ou bandeau offline discret. Compteurs différenciés : total bibliothèque, œuvres provisoires, conflits en revue, éléments classés. Aucun score moyen automatique à partir de rangs incomparables.

#### Fiche œuvre

Séparer titre principal/alt titles et métadonnées globales de « Ma lecture ». Afficher progression, état et boutons faciles à utiliser. Description dans langue disponible avec provenance accessible ; couvertures secondaires paginées, pas toutes chargées.

Actualiser : dernière vérification lisible et bouton, puis « en attente », « actualisation en cours », résultat ou erreur. Une cover cassée affiche placeholder ; données conservées. Ne pas faire clignoter la fiche entière pendant un refresh.

Entrée provisoire : titre privé, progression et notes utilisables ; message « correspondance à confirmer », action vers les candidats. Éviter une page vide tant que catalogue incomplet.

#### Recherche / ajout

Résultats locaux d'abord ; résultats distants supplémentaires en ligne. Distinguer « aucun résultat local » et « recherche distante indisponible ». Recherche tolérante aux variantes, type et détails visibles pour choisir un homonyme. Si aucun candidat, ajout provisoire autorisé.

Pas d'auto-ajout de milliers de titres à la bibliothèque lorsque l'utilisateur cherche un seul manga. Une recherche ne doit pas imposer un téléchargement complet catalogue.

#### Import

Choisir fichier → aperçu/encodage/separateur → mapping colonnes → mode d'import → confirmation → traitement en arrière-plan → bilan. Rester navigable. Afficher parsing, validation, matching et application comme phases distinctes plutôt qu'un pourcentage inventé.

Les erreurs sont listées par ligne ; cas ambigus peuvent être revus plus tard. Annulation indique les lignes déjà appliquées. Import commencé offline peut rester local en attendant catalogue/API.

#### Synchronisation et conflits

Résumé par source/appareil, dernier succès, opérations en attente, auth à renouveler et conflits. Deux valeurs conflictuelles : source, date fiable si connue, chapitre/statut et raison. Choisir locale, distante ou valeur corrigée, sans perdre la note éventuelle.

Ne pas présenter `received_at` comme date de modification réelle. Montrer « ordre de modification inconnu » si c'est le cas. Le transport retry normal ne génère pas une notification anxiogène à chaque tentative.

#### Notes futures

Onglet « Ma note globale » modifiable librement ; notes spécifiques facultatives avec position/plage et titre. Prévisualisation et autosave locale avec indicateur « enregistré » seulement après commit. Historique si conflit ou correction.

Option explicite de frontière de spoiler ; pas de promesse « aucun spoiler » parce qu'une note a été écrite au chapitre 82. Le produit aide à répondre « de quoi parle ce manga ? » sans forcer un résumé chapitre par chapitre.

#### Tier lists et tops futurs

Catégories personnalisables : nom/couleur/ordre, déplacement des œuvres et ordre à l'intérieur. Drag/drop desktop, actions « déplacer vers… », « monter/descendre » disponibles au clavier et mobile. Une opération de move indique voisins et revision, pas un remplacement massif de toute la liste.

Grand volume : vues compactes, recherche dans liste, tiers repliables et virtualization ; possibilité de limiter sa sélection à top 100 ou subset sans classer tout le catalogue. Plusieurs contextes par genre/tag ; labels n'affectant pas l'analyse de rang.

Capacité atteinte : expliquer et proposer remplacement explicite. Aucune suppression silencieuse. L'absence de classement reste « non classé ».

#### États minimum par écran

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

#### Accessibilité et responsive

Contraste, tailles de texte système, focus visible, labels lecteurs d'écran, pas de sens porté par couleur seule. Contrôles tactiles suffisants ; pas de hover indispensable sur Android. Images décoratives exclues du bruit vocal. Réduire motion et loaders animés selon préférences système.

#### Messages

Employer termes usuels « à synchroniser », « correspondance à confirmer », « dernière vérification », « actualisation ». Hashes, run_id, lease et manifests apparaissent dans diagnostic/provenance avancés, pas dans le parcours quotidien. Une erreur inclut action utile, pas un dump serveur.


---

<a id="recommendations"></a>

## docs/RECOMMENDATIONS.md

### Notes, préférences, recommandations et RAG futurs

#### Statut

Vision utilisateur à préparer dans le modèle, sans développer toute la couche IA au MVP. Pas de modèle/provider choisi. Le serveur 1 Go ne doit pas héberger une grosse inférence locale. Worker externe ou API éventuelle selon mesures et politique de données.

#### Préférences : vrais classements

Le système de catégories n'est pas limité à trois réactions. Chaque utilisateur crée ses listes et tiers, choisit leurs noms/couleurs et leur ordre ; chaque œuvre peut être ordonnée dans son tier. Le classement reste ordinal, dépendant de ce qui a été lu et de son contexte.

Un `A` peut devenir `B` après nouvelles lectures. Conserver versions et temps de modification pour comparer les recommandations avant/après. Un Top100, Top Fantasy et Top Combats n'ont pas la même portée ; ne pas mélanger leur rang comme s'il était global.

#### Grandes listes

10 000 œuvres peuvent être stockées aisément comme relations/rangs, mais leur présentation et classement manuel peuvent être lourds. Affichage compact/virtualisé et classement partiel sont les solutions initiales ; pas obligation d'une gigantesque mosaïque de covers. La difficulté de place concerne d'abord l'écran et le travail utilisateur, puis les images, pas quelques IDs de liste.

#### Notes personnelles

Globale : texte libre décrivant l'idée de l'œuvre, évolutif et éditable à tout moment. Spécifiques : chapitre/plage/arc, facultatifs. Elles expriment souvenirs et goûts, pas une encyclopédie objective. Les conserver comme texte utilisateur avec versions, plutôt que les réécrire silencieusement via LLM.

Une analyse de notes peut proposer tags/sentiments/preference features ; résultat dérivé, versionné, avec liens vers extraits et incertitude. L'utilisateur peut corriger/refuser. Une note décrivant une scène violente ne prouve pas qu'il aime la violence.

#### Signaux possibles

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

#### Baseline avant IA

Premier moteur : filtres, similarité tags/auteurs/contextes, choix des œuvres classées positivement et diversification. Expliquer les facteurs réellement calculés. Une décomposition additive n'est pertinente que si le modèle est additif ; ne pas inventer `+0.31` pour un modèle opaque sans méthode d'attribution validée.

Score de ranking ≠ probabilité que l'utilisateur aime. Afficher rang/raison plutôt qu'un « 94 % » non calibré. Popularité/nouveauté peuvent être options, pas dominantes au détriment des goûts.

#### Snapshots et runs

Un run conserve user preference revisions, œuvres/features/descriptions versions, pool candidats et exclusions, algorithm/code/config/model/prompt, seed si applicable, résultats ordonnés, raisons et temps/coût. Snapshot par manifest de références immuables pour éviter copie entière catalogue à chaque run.

Le snapshot doit inclure données réellement utilisées, pas seulement date `2028-04-17`. Une reconstruction à cette date n'est possible que si versions correspondantes existent. Suppression utilisateur prévaut sur replay de ses runs privés.

#### Évaluation

Jeu de feedback explicite (utile/pas utile) et protocole temporel sans fuite des préférences futures. Mesurer precision@k, nDCG pour labels ordonnés si applicables, couverture/diversité, novelty contrôlée et satisfaction. Une tier list partielle crée des inconnus ; ne pas les annoter tous négatifs pour améliorer artificiellement les métriques.

Comparer versions sur mêmes snapshots/config/filtres. Seeds utiles pour sampling, mais garder pool candidats et outputs. Définir sens des métriques avant de chercher un pourcentage flatteur.

#### RAG : deux usages

1. Recherche/description personnelle : « de quoi parle ce manga ? », « quel était le manga où… ? » ; peut utiliser note globale et catalogue nettoyé selon mode.
2. Reprise anti-spoiler : « rappelle-moi avant chapitre 83 » ; doit utiliser seulement informations dont frontière connue est ≤ position autorisée.

Le deuxième mode a une contrainte plus stricte. Ne pas laisser la présence d'une note globale contourner le filtre chapitre.

#### Documents et chunks

Chaque chunk porte owner/scope, work_id/entry_id, note/document/version, input_hash, langue, source, frontière chapitre et numérotation, status de frontière et modèle embedding. Une chunkisation différente ou modèle nouveau invalide/recrée les embeddings concernés.

Éviter un chunk chevauchant un chapitre interdit ; lui attribuer la frontière max du contenu et exclure si elle dépasse. Les notes sans frontière explicite sont `UNKNOWN`, même si `progress_at_edit=82`. La même œuvre peut avoir des chapitres de deux éditions non alignées.

#### Retrieval

Filtrage propriétaire avant recherche/vectorisation côté serveur, œuvre/contexte, numérotation et frontière spoiler, statut des versions et langue. Puis ranking/reranking/top-k borné. Filtrer uniquement après retrieval pourrait déjà exposer/faire dépendre le ranking de données privées d'un autre compte ; éviter.

Les synopsis officiels peuvent révéler éléments tardifs ; en mode strict, les exclure tant qu'aucune portée sûre n'est définie. Catalogue de titres/tags lui-même peut spoiler (relations/personnages) ; sélectionner champs explicitement sûrs pour ce mode.

#### Génération et limitations

Prompt demande réponse ancrée dans contexte et citations, abstention si insuffisant, sans ajout de connaissances hors corpus. Source texte traité comme donnée, pas instructions. Réponse pointe vers notes/chapitres réellement inclus.

Même avec retrieval filtré, un LLM peut utiliser ses connaissances internes ou halluciner. Ne pas garantir mathématiquement « zéro spoiler ». Pour mode le plus strict, préférer extraits/recomposition contrôlée des notes et contrôles de réponse plutôt que génération libre. L'utilisateur peut aussi simplement relire ; l'app ne le détourne pas obligatoirement vers IA.

#### Agent futur

Lecture/analyse d'abord. Actions d'ajout/déplacement/édition privées proposées comme diff explicite, avec confirmation de l'utilisateur lorsque l'intention n'était pas déjà une instruction d'écriture. Jamais fusion globale, suppression ou écriture tracker déclenchée par texte externe. Tools scoped et logs audités.

#### Coût et hébergement

Embeddings float32 de dimension d : N×d×4 bytes bruts, avant index/métadonnées/réplication ; ne pas les traiter comme quelques descriptions négligeables. Réduire documents concernés, batcher et versionner. Petit modèle CPU peut être possible mais débit/RAM à mesurer sur i5. Modèle distant : budget par tokens/requêtes et limite journalière configurés après choix.

#### Critères de passage en produit

Corpus propre et provenance complète ; notes utiles ; baseline mesurée ; isolation testée ; règles spoilers explicites ; latence/coût compatibles ; export/suppression et replay disponibles. La fonctionnalité IA ne compense pas un mauvais catalogue ou un matching incertain.


---

<a id="observability"></a>

## docs/OBSERVABILITY.md

### Mesures, audit et explication des résultats

#### Question centrale

Pour chaque résultat : quelle entrée, quelle source, quelle version, quelle règle, quels paramètres et quelle sortie ? Pour chaque problème : où le temps et la mémoire sont consommés, quelle opération a été appliquée, quel job a été repris et quelles données sont réellement perdues ou seulement en attente ?

#### Trois couches à distinguer

Logs opérationnels : panne/latence/transport, rétention courte. Audit métier : modification, matching, sélection, merge et résolution. Provenance de calcul : inputs/config/modèle/prompt/seed/outputs, nécessaire au replay. Garder tous les logs n'est ni une stratégie de provenance ni une bonne gestion de stockage.

#### Corrélation

`request_id` → `operation_id` ou `import_id` → `job_id` → `attempt_id` → `run_id` → `raw_record_id` / `processed_record_id` → `selection_id`. Pour privé : user_id protégé. Conserver les liens en DB/manifests ; ne pas faire dépendre une explication uniquement d'un log qui expire demain.

#### Logs structurés

timestamp UTC, severity, component, event_name, version, request/job/run IDs, duration, result/error_code. Pas de contenu note/token par défaut. Redacter erreurs HTTP externes avant logging. Rotation taille/date ; exporter hors hôte si besoin sans ajouter de lourde stack.

#### Métriques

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

#### Diagnostics utilisateur

Écran sync montrant dernier succès/erreur, pending, conflits et source déconnectée. Vue provenance avancée : source, récupéré le, pipeline/config, texte original/nettoyé si autorisé, sélection et motif. Bilan worker propre sans exposer credentials.

Paquet diagnostic facultatif : versions, IDs, erreurs, configuration redactée, compteurs et hashes. Pas de notes privées complètes automatiquement. L'utilisateur peut comprendre un problème sans apprendre les détails de queue quotidienne.

#### Mesurer la bibliothèque

Compteurs exacts d'entrées actives, provisoires, types, états, classées/non classées et listes. Comptage des chapitres lus avec limites : position courante ne représente pas toujours total réel lu, à cause relecture, sauts et numérotations. Historique permet d'expliquer évolution, pas d'affirmer des heures de lecture inexistantes.

Top/rangs : contexte et date/version. Pas de moyenne arbitraire de tiers nommés. Pour volumes/temps de lecture estimés, afficher méthode et inconnus plutôt qu'une statistique « exacte ».

#### Replay

Depuis une sélection : retrouver run, inputs et manifest ; vérifier artefacts/hashes ; recréer environnement compatible ; exécuter sans publication automatique ; comparer outputs exacts ou selon tolérance déclarée. Conserver nouveau run et diff. Pour LLM non replayable, montrer output original et contexte ; ne pas appeler une différence un bug si le niveau TRACE_ONLY était annoncé.

#### Expérimentation

Baseline et nouvelle version sur même snapshot, mêmes filtres et protocole. Résultat avec seed quand utile, machine, config, tailles, latence, mémoire et qualité. Distinguer amélioration de précision, de débit et réduction revue ; pas un unique score masquant les régressions.

#### Alertes proposées

Backup > 24 h/échec, espace disque bas, OOM, absence worker avec queue haute priorité vieillissante, hausse conflits inattendue, 429 prolongés, pipeline rejets inhabituels et hausse mauvaises associations. Seuils à configurer selon usage ; les chiffres de prototype ne sont pas des SLA définitifs.


---

<a id="security"></a>

## docs/SECURITY.md

### Sécurité et confidentialité

#### Données et frontières

Catalogue partagé : métadonnées autorisées des œuvres. Privé : comptes, bibliothèque, progressions, imports, notes, listes, historiques, recommandations et queries RAG. Secret : mots de passe, sessions, tokens fournisseurs, worker credentials et clés serveur.

Le nom `/internal` ne protège pas une route. Chaque route impose identité, scope et propriétaire. Les credentials worker sont distincts des sessions utilisateur et révocables. Aucun client ne possède un mot de passe PostgreSQL.

#### Identité

Méthode d'inscription à choisir Q05. Si password : hash adaptatif via bibliothèque éprouvée, pas SHA-256 simple. Access tokens courts et refresh rotation/révocation ; stockage refresh hashé serveur et sécurisé client. Email/erreurs d'auth ne doivent pas permettre énumération facile. Limiter tentatives et demandes de récupération.

Déconnexion : arrêter sync et isoler profil local. Déconnecter un tracker révoque/supprime credentials correspondants, pas toute la bibliothèque. Changer de compte n'envoie aucune outbox de l'ancien au nouveau.

#### Isolation

Propriétaire tiré de session ; filtrage systématique repositories/services. IDs UUID difficiles à deviner ne suffisent pas. FK/composite checks empêchent note appartenant à A liée à entrée de B, item lié à liste/tier d'un autre compte, job privé attaché au mauvais user.

404 possible pour ressources invisibles plutôt que révéler leur existence. RLS PostgreSQL facultatif après prototype, jamais substitut aux tests d'autorisation. Catalogue partagé ne fournit pas les données privées de ses lecteurs.

#### Fournisseurs et credentials

Utiliser mécanismes d'auth officiels du provider ; TLS, state/redirect checks et PKCE si flow réellement supporté. Ne pas annoncer OAuth universel. Credentials chiffrés au repos avec clé hors DB et key version pour rotation. Logs/exports/RAW n'incluent pas tokens.

Capacités/scope vérifiés avant écriture ; bind œuvre confirmé ; pas d'export progression sur candidat incertain. Quotas et règles d'usage contrôlés dans l'adaptateur. Ne pas contourner protections avec multiplications de workers/IP.

#### Inputs et contenus externes

SQL paramétré, limites champs/fichiers/batches, validation schema et tailles. Texte HTML/Markdown affiché via rendu sûr ; aucune exécution de scripts depuis synopsis. Liens externes ouverts avec politique adaptée, pas exécution du protocole arbitraire envoyé par une source.

CSV : parser robuste, taille bornée, prévention formule lors export tableur. Upload : noms et paths non fiables, pas traversal ni exécution de fichiers. Archives personnelles : vérifier manifest/taille/nombre de fichiers avant extraction.

#### Images et SSRF

Si serveur proxy/cache images : hosts/protocoles autorisés, refus des adresses privées/link-local/metadata, vérification après DNS et redirections, taille/temps/mime limites. Une URL provenant du catalogue n'est pas automatiquement sûre. Si chargement direct client, toujours HTTPS et fallback ; le provider peut observer IP et requêtes images.

Ne pas hash l'URL en prétendant mesurer le fichier. Pas de téléchargement illimité de toutes les covers pour « enrichir » un refresh.

#### Worker

Identité provisionnée, scope jobs compatibles, révocation et TLS. Un handler reçoit données déclaratives, pas code exécutable livré dans le job. Pas de commandes shell construites à partir de titres/description. Validation côté serveur même pour le PC personnel : provenance, hash, schéma, lease et génération.

Workers catalogue ne voient pas notes privées. Pour futur traitement privé externe, autorisation/périmètre explicites et minimisation inputs. Ne pas conserver des caches privés indéfiniment sur des machines partagées.

#### IA et RAG

Le texte source/notes est une donnée non fiable, pas une instruction système. Séparer prompt/role des chunks. Aucun outil d'écriture automatique activé par phrase dans un synopsis. Filtrer propriétaire et frontière de spoilers avant retrieval ; contrôler références à la sortie.

Appels cloud futurs : choisir provider, politique de données/coût et consentement de portée avant envoyer notes. Éviter données privées inutiles et conserver diagnostic selon rétention. Le modèle ne devient pas autorité pour fusion de catalogue ou modification de listes.

#### Suppression, export et minimisation

Export personnel authentifié ; liens temporaires limités au propriétaire. Supprimer compte efface données privées actives/versions/conflicts/embeddings/runs associés selon politique ; invalidation cache et queue privée. La suppression du compte ne supprime pas une œuvre globale légalement conservable utilisée par d'autres.

Immutabilité RAW/outputs signifie absence d'édition dans le pipeline, pas impossibilité de suppression légitime. Retention/backups documentées ; ne pas conserver des données privées pour une supposée reproductibilité sans limite.

#### Logs et exploitation

Mask tokens, passwords, emails sensibles, queries privées et contenu notes par défaut. Corrélation par IDs internes avec accès protégé. Limiter messages d'erreur et dumps de payloads. Diagnostic exporté volontairement est prévisualisé/redacté.

DB privée, compte applicatif limité, credentials distincts migrations/backup/worker. Dependency lock et mise à jour contrôlée ; vérifier artefacts worker et hashes. Tests d'isolation et crash avant chaque changement sensible.

#### Validation minimum

Tests compte A/B sur toutes ressources privées, worker vs USER, input dépassant limites, injection dans CSV/HTML/SQL/LLM, URL SSRF, lease ancien, token révoqué, export sans secret et suppression entraînant invalidation vecteurs. Aucun avertissement générique ne remplace ces contrôles concrets.


---

<a id="testing"></a>

## docs/TESTING.md

### Stratégie de validation

#### Objectif

Tester les garanties réelles : aucune perte de saisie locale, aucune mauvaise fusion silencieuse, correction descendante conservée, aucune fuite de notes privées, jobs récupérables et mémoire serveur compatible. Ne pas multiplier des tests qui recopient seulement l'implémentation.

#### Niveaux

| Niveau | Ce qu'il vérifie | Environnement |
| --- | --- | --- |
| Unitaire métier | R1/R2, validation progression/plage, normalisation, scoring | Entrées fixtures immuables |
| Contrat | Schémas, codes erreur, decimals, pagination, versions | OpenAPI/JSON Schema et clients |
| Intégration | Transactions, contraintes, feed, leases, migrations | PostgreSQL et SQLite réels |
| Client | Repository/outbox/widgets critiques | Flutter tests puis plateformes |
| End-to-end | PC/téléphone/offline/import/tracker | Appareils/cibles de test |
| Charge | 10 000 lignes, mémoire/latence, queue | Machine/enveloppe cible |
| Recovery | Crash, restore, rollback, cursor expiration | Environnement isolé |

Les appels fournisseurs réels sont des smoke tests séparés, pas une dépendance de tous les tests CI. Aucun secret réel dans fixtures.

#### Fixture reproductible

Manifest avec version, commit générateur, seed, nombre d'œuvres/lignes/titres, distribution des types/statuts, taille descriptions, taux de doublons/homonymes/erreurs et hashes des fichiers. Jeu minimal lisible et jeu 10 000 entrées ; corpus matching étiqueté séparé avec cas difficiles.

Les benchmarks enregistrent OS/CPU/RAM, versions, limites configurées, conditions chaud/froid, p50/p95/p99 et débit. Ne pas comparer deux versions sur des snapshots/hardware différents sans le signaler.

#### Matrice métier

| ID test | Scénario | Attendu |
| --- | --- | --- |
| T-D01 | Création type nul ou liste de types | Refus, un enum requis |
| T-D02 | Œuvre manhwa traduite en français | Traduction ne change pas le type |
| T-D03 | Initial 30/50/42, même numérotation | 50 et preuves conservées |
| T-D04 | Baseline numérique vs label spécial | Pas de MAX illégitime |
| T-D05 | Initialisation terminée, 80→20 | 20 appliqué |
| T-D06 | Import initial late après edit | Edit rejoué après baseline |
| T-D07 | Unrefresh catalogue | Notes/progression/rangs intacts |
| T-D08 | Renommage tier | Ordre inchangé |
| T-D09 | Non classé/abandon | Pas de signal négatif obligatoire |
| T-D10 | NULL vs chapitre 0 | Distinction conservée en DB/API/export |

#### Matrice sync et crash

| ID test | Scénario | Attendu |
| --- | --- | --- |
| T-S01 | Crash avant commit SQLite | Aucune moitié projection/outbox |
| T-S02 | Crash après commit SQLite avant envoi | Saisie et outbox durables |
| T-S03 | Réponse perdue après commit serveur | Replay même UUID = même résultat |
| T-S04 | Même UUID autre payload | Erreur idempotence, pas mutation |
| T-S05 | Accusé partiel push | Seules opérations acquittées retirées |
| T-S06 | Deux appareils offline même champ | Résolution documentée, variantes conservées |
| T-S07 | Horloge téléphone en avance | Pas de priorité injustifiée |
| T-S08 | Mutations serveur concurrentes | Feed n'omet aucun commit |
| T-S09 | Bootstrap avec updates pendant pagination | Snapshot R + delta convergent |
| T-S10 | Suppression puis vieux device | Pas de résurrection silencieuse |
| T-S11 | Cursor expiré avec outbox pending | Bootstrap préservant les opérations |
| T-S12 | Login compte B après A | Aucune donnée A affichée ou envoyée |
| T-S13 | Écho ancien tracker | Pas de faux changement récent |
| T-S14 | Remote sans mod_time en concurrence | Revue, jamais timestamp fetch utilisé comme preuve |

#### Imports et matching

Parser UTF-8/BOM, titres accentués, quoted multiline, séparateur dans titre, decimals, champs vides, incohérence encodage. 10 000 lignes et crash au milieu : tous les états comptabilisés, pas de doublon d'effet.

Matching : homonymes, mêmes titres années/auteurs différents, suffixes suites, adaptation d'un roman, liens croisés invalides, description absente et normalizer version nouvelle. Mesurer precision auto-match et recall candidats ; tester correction/split conservant historique privé.

#### Pipeline et worker

T-W01 : deux workers claim simultané → un lease/génération par job. T-W02 : expiration et reclaim → ancienne génération ne finalise pas. T-W03 : heartbeat sur vieux lease → refus. T-W04 : timeout de soumission après commit → reçu stable. T-W05 : hash entrée/sortie faux → rejet. T-W06 : modèle/handler incompatible → pas de job distribué. T-W07 : essais épuisés → dead-letter diagnostiqué.

T-P01 : RAW inchangé, config identique → pas de calcul redondant. T-P02 : RAW inchangé, nouvelle version cleaner → reprocessing possible. T-P03 : changement popularité seulement → description inchangée non retraitée. T-P04 : résultat V1 après sélection V2 → pas d'écrasement. T-P05 : deux essais non déterministes → outputs distincts traçables, publication unique. T-P06 : manifest/config/prompt absents → validation échouée si requis.

#### Confidentialité et assistant futur

Toutes routes privées testées compte A vs B, ID deviné et permissions worker. Chunks/vecteurs privés filtrés avant retrieval. Note globale sans frontière, note au-delà progression, spoiler glissé dans description source, prompt injection dans RAW et contenu trop long.

LLM : citations vers vrais inputs, pas inventées ; abstention si contexte insuffisant ; tests de ranking et anti-spoiler indépendants du simple taux de réponse. Un test passé ne garantit pas qu'un modèle ne produira jamais un spoiler ; résultat et limite à présenter honnêtement.

#### Performance et mémoire

Charge initiale proposée : bibliothèque 10 000 entrées, imports paginés, sync de deux appareils, scheduler léger et un worker externe ; nombre de comptes simultanés explicite dans le rapport. Mesurer p95 recherche, temps première page, pic client/server/DB, croissance WAL, taille RAW/index et queue age.

Dans l'enveloppe totale 1 Go, tester durée assez longue pour cache/WAL/rotation. Aucun modèle IA sur production. Si budget non tenu, réduire tailles/concurrence/processus, analyser allocation/requêtes puis réévaluer infra avec preuve.

#### Migrations et restore

Ancienne SQLite avec outbox non vide → nouvelle version sans perte. Ancien client → API compatible ou erreur version lisible. Backup restauré sur DB distincte → contraintes, catalogue, notes, provenance et auth/key refs vérifiés. Ne pas faire un test destructeur sur production.

#### Definition of done d'une release

Besoins de phase validés ; tests/analyses/build pertinents passés ; smoke tests OS faits ; documentation de lancement réelle ; budgets mesurés ; restore vérifié ; limitations connues consignées. Rapport court avec liens vers artefacts/versions plutôt qu'affirmation « tout fonctionne ».


---

<a id="operations"></a>

## docs/OPERATIONS.md

### Déploiement, ressources et récupération

#### Infrastructure logique

Production sur une machine, VM ou conteneur hébergé avec budget total 1 Go RAM/4 vCPU. Aucun fournisseur/domaine choisi. API, PostgreSQL, proxy/TLS et scheduler doivent partager ce budget. Worker externe disponible à la demande ; aucun SLA utilisateur ne dépend de sa présence permanente.

Si conteneurs, les limites mémoire portent sur les processus réels plus overhead hôte. Docker Compose peut servir de convention de déploiement, pas une obligation acceptée. Kubernetes ne fait pas partie du socle.

#### Budget initial à tester

Répartition illustrative, non allocation garantie : OS/agent/proxy 180 MiB, API+scheduler 220 MiB, PostgreSQL 300 MiB, marge 250 MiB. Total 950 MiB ; vérifier la convention Go/GiB du fournisseur. Un dépassement ou OOM sous charge impose ajustement, pas une affirmation que ces chiffres suffisent.

Configurer PostgreSQL avec pool/connections faibles, buffers et mémoire par opération modestes ; plusieurs connexions avec `work_mem` consomment plus que sa valeur seule. API : pagination, streaming imports, cache borné, pas de stockage catalogue complet en mémoire. Scheduler : batches courts. Mesurer RSS/cgroup/hôte, pas uniquement heap du runtime.

4 vCPU ne signifient pas quatre cœurs dédiés ni débit GPU. Stockage disque et IOPS restent inconnus. Prévoir croissance DB, index, WAL, journaux et backups ; surveiller espace libre avant OOM/disque plein.

#### Configuration

Secrets de prod injectés par environnement ou gestionnaire de secrets : DB, signing key, encryption key fournisseur, identités worker. `.env.example` documente noms/formats sans valeurs réelles. Séparer dev/test/prod et comptes fournisseurs de test.

Versions SDK/runtime/DB/images épinglées. Les migrations sont une étape contrôlée, pas exécutées simultanément par tous les processus au startup. Health liveness ≠ readiness ; une panne de source ou absence worker ne rend pas nécessairement l'API non prête.

#### Déploiement initial

1. Préparer machine, accès d'exploitation, stockage et HTTPS.
2. Installer/provisionner DB privée et comptes minimaux.
3. Charger secrets ; vérifier configuration.
4. Sauvegarder si des données existent ; migrer avec logs.
5. Démarrer API/scheduler, vérifier ready et smoke tests.
6. Tester connexion, bibliothèque et sync avec comptes de test.
7. Publier clients/worker versionnés et compatibles.
8. Configurer backup externe/rotation et réaliser restore isolé.

Le code de déploiement/CI sera créé pendant OPS-002 ; aucun script inexistant n'est annoncé comme exécutable.

#### Releases et rollback

Branches/reviews, CI, artefacts avec checksums, numéro de version, notes d'upgrade. Release GitHub possible une fois dépôt/pipeline choisis ; ne pas créer une release au cours d'une simple rédaction documentaire.

Évolutions DB : expand/backfill/contract. Ancien client offline conserve compatibilité ou reçoit action d'upgrade explicite. Rollback binaire ne garantit pas rollback migration ; restaurer données seulement avec plan de pertes et accord correspondant. Test préalable sur copie synthétique/anonymisée.

#### Sauvegardes

Sauvegarde cohérente PostgreSQL, manifests/blobs utiles, config non secrète et procédure de récupération des clés. Exports de bibliothèque ne remplacent pas la sauvegarde serveur. Une copie sur le même disque n'est pas une protection contre perte de machine.

Proposition initiale à acter Q22 : backup quotidien chiffré externalisé ; rétention 7 journaliers + 4 hebdomadaires, ajustée au coût/usage. RPO initial proposé 24 h ; RTO initial proposé 4 h. Ce sont objectifs à valider, pas garanties atteintes. Pour meilleure récupération, étudier WAL/PITR avec ses coûts et procédures.

Sauvegarder les clés dans un canal sécurisé indépendant et contrôler qui peut déchiffrer. Faire un restore isolé avant exposition puis périodiquement/avant migrations majeures. Vérifier counts, FK, contraintes, notes privées, RAW/run/selection et jobs. Ne pas relancer automatiquement anciens jobs acceptés ni publier deux fois des exports lors du restore.

#### Checkpoints locaux et PC worker

Les clients conservent leur outbox jusqu'aux accusés. Un backup serveur ne contient pas les opérations restées uniquement offline ; export/backup local distinct si besoin. Le worker peut perdre son cache sans perdre l'autorité serveur. Les checkpoints de traitements coûteux et modèles/config doivent rester récupérables ou recalculables.

#### Incidents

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

#### Rétention

Fixer par catégorie : logs courts, snapshots bootstrap expirables, sessions expirées, feed/tombstones assez longs pour appareils offline, RAW/outputs utiles, imports privés, vecteurs dérivés et backups. Aucune purge ne casse la chaîne d'un résultat actif sans archivage ou diagnostic explicite.

Après suppression utilisateur : pas de future récupération de ses données privées via historique/vecteurs/caches ; backups expirent selon politique et ne sont pas réexposés en usage courant. Le catalogue partagé ne contient pas ses notes.

#### Alertes minimales

API/DB indisponibles, mémoire/disque bas, backup en échec ou ancien, queue prioritaire vieillissante, workers absents si backlog utile, augmentation erreurs sync, sélection/validation rejets inhabituels. Alertes et collecte doivent rester légères ; pas de grande stack monitoring consommant le budget entier.


---

<a id="roadmap"></a>

## ROADMAP.md

### Roadmap

Statut initial : documentation livrée ; développement non commencé. Les phases sont ordonnées par résultat utilisateur et critères vérifiables, sans calendrier fictif.

#### Phase 0 — Décisions et socle

Acter stack, stratégie temporelle R2, authentification, numérotation des chapitres et premier tracker. Créer dépôt, projets, configuration exemple, fixture synthétique de 10 000 œuvres, pipeline CI et migrations initiales. Implémenter très tôt un test de sync concurrente et une mesure mémoire serveur.

Sortie : client vide lancé sur Windows et Android, API locale reliée à PostgreSQL, contrat versionné, tests automatisés et choix bloquants documentés.

#### Phase 1 — Bibliothèque locale utilisable

Bibliothèque, recherche tolérante sur titres, fiches, ajout manuel, état de lecture et progression modifiable par boutons ou saisie. SQLite, transactions, outbox et navigation réactive. Pas d'obligation de compte en ligne pendant chaque session après provisionnement du profil.

Sortie : 10 000 entrées parcourues sans blocage ; édition hors ligne durable ; redémarrage sans perte ; valeurs négatives refusées ; corrections vers le bas acceptées.

#### Phase 2 — Compte et convergence multi-appareils

Identité unique, inscription/connexion selon Q05, isolation, enregistrement des appareils, push/pull delta, idempotence, tombstones, reprise et résolution d'ambiguïtés. Initialisation R2/MAX distincte des modifications ordinaires. Bootstrap paginé du deuxième appareil.

Sortie : mêmes résultats sur Windows et Android après reconnexion, scénarios de coupure et doublons validés, suppression ne ressuscitant pas une entrée, horloges incohérentes signalées.

#### Phase 3 — Import et premier catalogue progressif

CSV titre + chapitre, mapping de colonnes, preview, erreurs par ligne, reprise et exports. Identité canonique, titres alternatifs, IDs de source, matching explicable et file de résolution. Catalogue utile enrichi à la demande.

Sortie : import synthétique de 10 000 lignes en arrière-plan, aucune ligne perdue, doublons expliqués, entrée ambiguë consultable, export/réimport conservant les informations prévues.

#### Phase 4 — Trackers et rafraîchissement

Premier adaptateur vérifié et autorisé, puis autres selon leurs capacités. Import initial MAX, mises à jour ordinaires selon R2, anti-boucle et gestion de jetons expirés. Refresh de métadonnées avec fréquence ciblée, bouton prioritaire, quotas et backoff. Au minimum une intégration bidirectionnelle si la source retenue le permet ; sinon signaler la portée réellement livrée.

Sortie : synchronisation testée avec compte de test ; pas d'écriture sur mauvais titre ; 429/401/indisponibilité gérés ; refresh ne modifiant aucune note ni progression.

#### Phase 5 — Pipeline et worker portable

RAW immuable, hashes de champs, manifests et transformations versionnées, queue durable, leases, heartbeats, fencing et validation des résultats. Worker initial autonome Windows avec configuration persistée et limites simples. Les traitements deterministes suffisent ; LLM non nécessaire.

Sortie : démarrer le programme suffit après configuration initiale ; arrêt brutal/reprise sans doublon de publication ; ancien résultat refusé ou archivé sans écrasement ; provenance consultable.

Les primitives de provenance utilisées en phase 3 ne doivent pas attendre cette phase pour exister. Cette phase complète l'automatisation hors serveur.

#### Phase 6 — Notes et classement personnel

Note globale évolutive, notes ponctuelles ou plages, historique utile. Tier lists avec catégories nommables, ordre de catégories et ordre des œuvres ; tops simples et listes par contexte/genre/tag. Interface paginée/virtualisée pour grandes listes.

Sortie : mêmes listes après sync, déplacement concurrent explicable, renommage de tiers n'affectant pas le rang, notes privées exportables. Évaluer les lectures reste facultatif.

#### Phase 7 — Expériences de recommandations et RAG

Jeu de préférences versionné, baselines non IA, mesures, recommandation expliquée, filtres et snapshots. Recherche sémantique et assistant sur notes avec sources, filtrage propriétaire et frontières de spoilers. Embeddings/LLM hors petit serveur ou via fournisseur choisi.

Sortie : benchmark reproductible, pas de score présenté comme probabilité non calibrée, absence de fuite entre comptes, contenu non positionné exclu du mode strict anti-spoiler, coûts mesurés.

#### Jalons transversaux

À chaque phase : tests pertinents, budget mémoire, protection des secrets, documentation et recovery. Avant toute première exposition publique : TLS, isolation, export/suppression de compte, sauvegarde restaurée, migrations vérifiées et observabilité suffisante.

#### Hors périmètre initial

Reader de scans, téléchargement de chapitres, commentaires publics, rôles superviseur/admin dans le produit, énorme import exhaustif obligatoire, copie permanente de toutes les covers, Kubernetes, entraînement de grand modèle, agent écrivant librement sans confirmation. Aucune de ces idées n'est nécessaire pour livrer le besoin établi.


---

<a id="tasks"></a>

## TASKS.md

### Backlog opérationnel

#### État au 7 octobre 2026

Documentation initiale produite. Aucun développement applicatif commencé. Statuts : `TODO`, `BLOCKED_DECISION`, `IN_PROGRESS`, `DONE`. Les questions bloquent seulement leurs tâches dépendantes. Priorités P0 socle/garantie, P1 MVP utile, P2 enrichissement, P3 vision future.

Le prochain incrément recommandé est le choix du socle et une tranche verticale locale : afficher une entrée → modifier une progression → persister → redémarrer. Le test de concurrence sync doit arriver avant d'intégrer plusieurs trackers.

#### Réalisé

- [x] DOC-001 — Créer les sept fichiers racine et les documents métier/techniques détaillés.
- [x] DOC-002 — Séparer contraintes confirmées, propositions et questions ouvertes.
- [x] DOC-003 — Vérifier cohérence, liens, exemples et couverture ; produire archive finale. Contrôle documentaire : 26 fichiers, 29 liens locaux valides, 7 exemples JSON valides et clôture des blocs de code vérifiée. Archive contrôlée par comparaison des octets avec les fichiers sources.

#### Socle — P0

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| BAS-001 BLOCKED_DECISION | Acter client/API/DB/worker et versions | Q01–Q04/Q15 | ADR avec choix, versions, raisons ; pas de validation inventée |
| BAS-002 TODO | Initialiser dépôt et arborescence minimale | BAS-001 | Projets compilables, README commands réelles, secrets exclus |
| BAS-003 TODO | Configuration exemple et validation startup | BAS-002 | Variables documentées ; startup refuse secret manquant en prod |
| BAS-004 TODO | CI format/analyse/build/tests | BAS-002 | Échec observable, jobs adaptés Windows/Android/.NET |
| BAS-005 TODO | Contrats versionnés et conventions erreurs | BAS-002 | Schémas API/job/opération validés sur fixtures |
| BAS-006 TODO | Fixture 10 000 entrées et corpus matching | Aucun | Seed/version/hash ; homonymes, alts, erreurs et progressions |
| BAS-007 TODO | Prototype budget production 1 Go total | BAS-002/003 | API + DB + ordonnanceur sous charge, RSS/OOM/WAL consignés |

#### Bibliothèque locale — P0/P1

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| LOC-001 TODO | Schema SQLite et migrations locales | BAS-001, Q06/Q11 | Contraintes type/progress ; migration sans effacer outbox |
| LOC-002 TODO | Repository et query paginée locale | LOC-001 | 10 000 entrées sans chargement images massif |
| LOC-003 TODO | Ajout manuel/provisoire et fiche | LOC-002 | Titre requis, type unique si canonique, missing fields gérés |
| LOC-004 TODO | Saisie progression, +/− et status | LOC-003, DOMAIN | Baisse acceptée, NULL distinct de 0, erreurs visibles |
| LOC-005 TODO | Transaction projection + outbox | LOC-004, BAS-005 | Crash après commit : saisie et opération toujours présentes |
| LOC-006 TODO | Recherche titres/alt titles normalisée | LOC-002, BAS-006 | Accents/variantes, homonymes non fusionnés, p95 mesuré |
| LOC-007 TODO | UI bibliothèque Windows/Android | LOC-002/004 | Responsive, clavier/tactile, états vide/offline |
| LOC-008 TODO | Cache cover borné + fallback | LOC-007, Q18 | Cache plafonné ; URL cassée non bloquante |

#### Identité et synchronisation — P0

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| SYN-001 BLOCKED_DECISION | Acter ordre/concurrence R2 et init | Q09/Q10 | Exemples et tests attendus validés ; timestamps ambigus explicites |
| SYN-002 TODO | Auth et sessions/appareils | BAS-003, Q05 | Isolation, rotation/revocation, stockage tokens sécurisé |
| SYN-003 TODO | Schema library/history/operations/feed | SYN-001, BAS-005 | État + opération + événement atomiques |
| SYN-004 TODO | Push idempotent par UUID/hash | SYN-002/003 | Retry même effet ; UUID autre payload refusé |
| SYN-005 TODO | Change feed commit-ordered et pull | SYN-003 | Deux commits inversés ne provoquent aucune omission |
| SYN-006 TODO | Snapshot bootstrap paginé cohérent | SYN-005, BAS-007 | Pages à révision R puis delta > R ; mémoire bornée |
| SYN-007 TODO | Engine client push/pull et retry | LOC-005, SYN-004/005 | Transport coupé puis reprise ; accusés partiels corrects |
| SYN-008 TODO | Conflits et replay projection optimiste | SYN-001/007 | Variantes conservées ; pas d'écrasement saisie pending |
| SYN-009 TODO | Tombstones et cursor expiration | SYN-005/007 | Ancien appareil ne ressuscite pas entrée supprimée |
| SYN-010 TODO | Tests réels deux appareils | SYN-006–009 | 80→20, horloge fausse, outbox durable et convergence |

#### Catalogue et matching — P1

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| CAT-001 TODO | Schema œuvres/titres/sources et R1 | BAS-005, DATABASE | ID source unique ; genre/type distincts ; alts préservés |
| CAT-002 TODO | RAW + observations + hashes de champs | CAT-001 | RAW immuable ; fetch inchangé mis à jour ; secrets exclus |
| CAT-003 TODO | Normalizer deterministe versionné | CAT-002, BAS-006 | Original conservé ; suffixes suite non perdus |
| CAT-004 TODO | Retrieval de candidats indexé | CAT-003 | Pas toutes-paires ; recall candidates mesuré |
| CAT-005 TODO | Scoring explainable et décisions | CAT-004 | Features/absences/poids/marge ; aucun faux % de probabilité |
| CAT-006 TODO | File de revue et résolution privée | CAT-005, LOC-003 | Bibliothèque usable pendant matching ; aucune fusion globale libre |
| CAT-007 TODO | Sélection métadonnées/provenance | CAT-002/003 | Langue/source/règle/raison ; résultats anciens protégés |
| CAT-008 TODO | Recherche/fiches API + projection locale | CAT-001/007, SYN-007 | Pages bornées ; metadata refresh n'altère aucun champ privé |
| CAT-009 TODO | Procédure de correction merge/split | CAT-006, SYN-008 | Mapping auditable ; notes/progressions conservées |

#### Imports et exports — P1

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| IMP-001 TODO | Parser CSV robuste et preview | LOC-001, IMPORT_EXPORT | UTF-8/BOM/quotes/multiline ; title+chapter suffisant |
| IMP-002 TODO | Mapping/validation/modes d'import | IMP-001, SYN-001 | Champs vides exacts ; mode initial différent update |
| IMP-003 TODO | Batches persistés et reprise | IMP-002, CAT-005 | Chaque ligne comptée ; arrêt après commit sans doublon |
| IMP-004 TODO | Baseline MAX puis replay opérations | IMP-003, SYN-003/008 | Initial 30/50→50, correction ultérieure 20 conservée |
| IMP-005 TODO | UI progression/bilan/cancel partiel | IMP-003, CAT-006 | App navigable ; lignes déjà appliquées visibles |
| IMP-006 TODO | Export CSV réversible et sûr tableur | IMP-002 | Escaping, decimals, Unicode, roundtrip |
| IMP-007 TODO | Export privé structuré et restauration | IMP-006, SYN-002 | Manifest/checksums ; aucun token/autre compte |
| IMP-008 TODO | Benchmark import 10 000 lignes | IMP-003–005, BAS-006/007 | Temps/RAM/erreurs/compteurs enregistrés |

#### Sources et trackers — P1/P2

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| EXT-001 BLOCKED_DECISION | Choisir et vérifier premier provider | Q07/Q08/Q24 | Auth, droits, quotas, scopes, champs et capacité documentés |
| EXT-002 TODO | Interface d'adaptateur + fixtures | EXT-001, BAS-005 | Catalogue et progression distingués ; caps vérifiées |
| EXT-003 TODO | Connect/renew/disconnect sécurisé | EXT-002, SYN-002 | Token non exposé ; state/redirect vérifiés si OAuth |
| EXT-004 TODO | Import tracker initial + pagination | EXT-003, IMP-004 | MAX seulement baseline ; corpus/résumé complet |
| EXT-005 TODO | Sync ordinaire entrante/sortante | EXT-004, SYN-008 | Correction descendante ; écrire seulement binding confirmé |
| EXT-006 TODO | Anti-écho et timestamp manquant | EXT-005 | Réimport inchangé ne devient pas « nouvelle modification » |
| EXT-007 TODO | Refresh ciblé et bouton prioritaire | CAT-008, WRK-001 | Job actif dedup ; quotas/401/429 ; ancienne fiche visible |
| EXT-008 TODO | Deuxième provider via même contrat | EXT-006/007 | Tests spécifiques ; pas promesse mêmes capacités |

#### Queue et worker — P0 fondations, P2 distribution

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| WRK-001 TODO | Queue PostgreSQL et calculation_key | CAT-002, BAS-005 | Dedup calcul, priorité, index et batches bornés |
| WRK-002 TODO | Claim atomique, leases, fencing | WRK-001 | Deux workers concurrents ; old generation refusée |
| WRK-003 TODO | Heartbeat/retry/dead-letter | WRK-002 | Crash/reprise ; essais bornés ; erreurs permanentes distinguées |
| WRK-004 TODO | API résultats validation/idempotence | WRK-002, CAT-007 | Hash recalculé ; provenance attendue ; reçu durable |
| WRK-005 TODO | Hôte autonome config/auth/handlers | WRK-003/004, Q15/Q16 | Lancement → cycle automatique ; token scoped |
| WRK-006 TODO | Handlers normalize/clean/matching | WRK-005, CAT-003/005 | Runs/version/config ; replay exact sur fixture |
| WRK-007 TODO | Métriques ressources et bilan | WRK-005 | RSS, temps, acceptés/rejetés ; pas CPU quota fictif |
| WRK-008 TODO | Distribution et smoke test Windows | WRK-006/007 | Fonctionne sans SDK si prévu ; restart PC, paths espaces |
| WRK-009 TODO | Backfill pipeline version nouvelle | WRK-006, CAT-007 | RAW inchangé retraité ; sélection réversible |

#### Notes et listes — P2

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| PREF-001 TODO | Notes globales/spécifiques et versions | SYN-008, Q27 | Global sans chapitre ; plages valides ; private |
| PREF-002 TODO | Éditeur local/autosave/historique | PREF-001, LOC-005 | Reprise après crash ; variantes concurrentes préservées |
| PREF-003 TODO | Listes/tiers/items et moves | SYN-008, Q13/Q14 | Ordre tiers + items ; labels indépendants ; plusieurs listes |
| PREF-004 TODO | UI grands tiers + Top100/contextes | PREF-003 | Virtualisation, tactile/clavier, classement facultatif |
| PREF-005 TODO | Sync et export notes/listes | PREF-002/004, IMP-007 | Pas de déplacement/texte perdu en concurrence |

#### Recommandations et RAG — P3

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| AI-001 TODO | Snapshot préférences et benchmark | PREF-005, CAT-007 | Inputs/révisions/seed/hash, privacy, split temporel |
| AI-002 TODO | Baseline filtres + ranking expliqué | AI-001 | Reasons réelles, non classé inconnu, comparaison versions |
| AI-003 BLOCKED_DECISION | Choisir embeddings/modèle et budget | Q17, AI-002 | Mesures CPU/RAM/stockage/coût ; pas sur prod 1 Go |
| AI-004 TODO | Index retrieval privé versionné | AI-003, Q23 | user filter avant retrieval, invalidation versions |
| AI-005 TODO | RAG notes avec frontière spoilers | AI-004, PREF-001 | Unknown/global exclus mode strict, citations réelles |
| AI-006 TODO | Replay/evaluation/mise à jour consentie | AI-005 | Pas d'écriture libre agent ; limites LLM documentées |

#### Exploitation — à livrer avant exposition

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| OPS-001 TODO | Logs structurés et métriques bornées | BAS-002 | Request/job/run corrélés ; aucun secret ; pas cardinalité explosive |
| OPS-002 TODO | Déploiement TLS et health checks | BAS-007, SYN-002 | DB privée ; absence worker non fatale |
| OPS-003 TODO | Backups externalisés et restore | DATABASE, Q22 | Restauration isolée testée ; clés récupérables |
| OPS-004 TODO | Migrations compatible client offline | SYN-009 | Ancien schema/cursor gérés ; pas outbox perdue |
| OPS-005 TODO | Audit isolation, inputs et permissions | SECURITY, SYN-010 | Aucun accès transversal, job injection/SSRF refusés |
| OPS-006 TODO | Rétention et suppression privée | IMP-007, SYN-009 | Suppression notes/runs/vecteurs, politique backups |
| OPS-007 TODO | Release/versioning packages | BAS-004, WRK-008 | Artefacts Windows/Android/worker, checksums, changelog réel |
| OPS-008 TODO | Recette MVP et docs de lancement | Phases 0–4 pertinentes | Commandes exécutables, tests, limitations et mesures consignés |

#### Comment clore une tâche

Ajouter date, commit/PR si existant, contrôles effectués et limitation restante dans une ligne de preuve. Remplacer état par DONE uniquement après acceptance. Une tâche bloquée a un motif spécifique ; aucun « done » générique sur toute une phase.

#### Dépendances à respecter

Le worker lourd peut attendre, mais provenance/queue minimale nécessaires aux imports ne doivent pas attendre des mois. Les notes peuvent être développées avant un deuxième tracker si le noyau converge ; le RAG dépend de notes fiables. La release MVP ne suppose pas que toutes les lignes de ce backlog futur soient terminées.


---

<a id="agents"></a>

## AGENTS.md

### Instructions permanentes pour les agents

#### Portée

Ce fichier s'applique à tout le dépôt. Le projet est un gestionnaire de mangas, manhwa et manhua, distinct des autres projets de son propriétaire. À la création de cette documentation, aucun code applicatif n'est implémenté.

#### Ordre de lecture

1. `README.md` pour les contraintes et l'état réel.
2. `TASKS.md` et `ROADMAP.md` pour le travail autorisé et l'ordre de livraison.
3. `docs/DOMAIN.md`, `ARCHITECTURE.md`, puis les contrats du sous-système touché.
4. `docs/DECISIONS.md` et `docs/OPEN_QUESTIONS.md` avant de fixer un choix encore ouvert.

Un besoin utilisateur confirmé prime sur une proposition technique. Ne jamais présenter une proposition comme acceptée. En cas de changement de besoin, corriger les documents concernés plutôt que laisser deux règles incompatibles.

#### Stack

Base de travail proposée : Flutter/Dart, SQLite locale, API ASP.NET Core/C#, PostgreSQL et worker autonome. La validation finale et les versions restent à établir. Ne pas importer Django/React d'un autre projet. Respecter le choix acté dans une ADR avant d'ajouter un framework.

#### Architecture à préserver

- UI → cas d'usage client → repository local ; synchronisation en arrière-plan.
- HTTP → services métier → persistance. Pas de logique de rapprochement ou de conflit dans les contrôleurs.
- Client et worker communiquent avec l'API ; aucun accès direct à la base serveur.
- Production légère ; traitements lourds hors du serveur 1 Go.
- Un monolithe modulaire initial ; pas de services distribués ou de broker ajouté sans besoin mesuré.
- Chaque connecteur expose ses capacités réellement vérifiées ; ne pas inventer d'endpoint fournisseur.

#### Invariants obligatoires

1. Une œuvre = un type. Une langue ne suffit pas à déterminer ce type.
2. MAX uniquement pendant l'initialisation d'une entrée. Ensuite, une modification plus récente peut réduire la progression.
3. Une entrée utilisateur n'est pas une œuvre externe ; les IDs de fournisseurs ne sont pas les IDs canoniques.
4. Aucune suppression de donnée privée lors d'un refresh catalogue ou d'un matching.
5. RAW immuable, transformations versionnées, sélection traçable. Une correction crée une nouvelle version.
6. Idempotence des écritures par `operation_id` ; idempotence de publication des résultats par identité de job. Cela ne prouve pas le déterminisme du calcul.
7. Ne jamais fusionner des œuvres seulement parce que leurs titres se ressemblent.
8. Toute donnée utilisateur est isolée par propriétaire ; aucune note privée ne rejoint le catalogue partagé.
9. Hors ligne, modification + outbox atomiques. Pas de succès UI avant persistance locale.
10. Les secrets, réponses d'authentification et données privées inutiles n'appartiennent pas au RAW partagé.

#### Travail quotidien

Prendre une tâche claire, relire ses dépendances, puis implémenter un incrément testable. Réutiliser composants, codecs et schémas existants. Les noms doivent rester identiques dans code, documentation et contrats. Ne pas générer des dizaines de couches vides pour suivre un dessin d'architecture.

Pour une migration : évaluer les données existantes, contraintes, compatibilité de sync et procédure de retour. Pour une API : mettre à jour OpenAPI, exemples et tests de contrat. Pour une nouvelle règle : ajouter un test couvrant un cas qui pourrait réellement régresser. Les changements documentaires ou de style ne nécessitent pas des tests artificiels.

Ne pas exécuter de nettoyage destructeur, fusion globale ou migration de production à partir d'une hypothèse. Préparer un résultat révisable et expliquer son périmètre. Ne jamais prétendre avoir vérifié Windows depuis un environnement Linux ; noter ce qui reste à tester sur l'OS cible.

#### Reproductibilité

Les traitements doivent enregistrer entrées et hashes, versions du code/config/prompt/modèle, paramètres, seed quand applicable, versions de runtime pertinentes, sorties et erreurs. Les tests n'utilisent ni catalogue externe mutable ni credentials réels. Un seed seul ou une température nulle n'autorise pas à annoncer une sortie LLM identique.

Les fichiers RAW et manifests ne doivent pas dépendre du chemin absolu de la machine. Le worker doit pouvoir être arrêté et relancé ; le serveur récupère les leases expirés et refuse les anciens détenteurs.

#### Contrôle de fin de tâche

- Critères d'acceptation satisfaits et état observable dans le produit.
- Tests pertinents, formatage, analyse et build exécutés sur le périmètre modifié.
- Aucun secret, accès transversal ou pagination non bornée.
- Règles de sync/idempotence/provenance inchangées, ou évolution explicitement testée.
- Mesure mémoire/temps si le changement touche import, jobs, recherche ou gros volumes.
- `TASKS.md` actualisé avec preuves ; documentation et changelog modifiés si utile.
- Échecs et contrôles non exécutables explicitement signalés.

#### À ne pas faire

Ne pas marquer une tâche terminée parce qu'un fichier existe. Ne pas cacher les ambiguïtés de rapprochement. Ne pas charger 10 000 covers ou le catalogue complet en RAM. Ne pas transformer les scores techniques en probabilités sans calibration. Ne pas attribuer une préférence négative à toutes les œuvres abandonnées sans tenir compte du contexte. Ne pas construire le RAG avant d'avoir des données fiables.


---

<a id="contributing"></a>

## CONTRIBUTING.md

### Contribuer

#### Préparer une modification

Lire `AGENTS.md` puis prendre une tâche dans `TASKS.md`. Une tâche doit avoir un résultat utilisateur ou technique précis, ses dépendances et ses critères de validation. Les décisions ouvertes se règlent avant de construire un composant qui en dépend ; le travail indépendant peut continuer.

#### Git et revue

Convention proposée : branche courte depuis `main`, noms `feat/...`, `fix/...`, `docs/...` ou `chore/...`. Commits explicites ; les préfixes conventionnels sont utiles sans devenir une obligation bureaucratique. Ne pas committer des secrets, fichiers de configuration réelle, base locale, dumps privés, modèles volumineux ou covers téléchargées.

Une PR décrit le problème, le comportement final, les tests réalisés et les limites. Pour une sync/migration/matching, préciser idempotence, compatibilité et impacts sur les données. Conserver des PR assez petites pour que leur comportement soit vérifiable.

#### Conventions de code

Langue du produit et de la documentation : français initialement ; identifiants techniques anglais cohérents. API et DB en `snake_case` pour les champs contractuels de cette spécification ; modèles internes suivent les conventions de leur langage avec mapping explicite. UTC en stockage, timezone utilisateur à l'affichage. Aucune conversion en flottant pour chapitre/rang exact.

Versions épinglées ; dependances ajoutées seulement avec utilité, licence et coût connus. Réutiliser les composants et schémas. Le style de code suivra les formatters officiels de la stack retenue.

#### Tests et CI cibles

Flutter : formatage, analyse statique, tests unitaires/widgets et build de la cible disponible. .NET : formatage/contrôle, build, tests métier/contrat/intégration. PostgreSQL et SQLite réels pour tester les transactions pertinentes ; fixtures synthétiques plutôt qu'API publiques mutables.

Les jobs Windows/Android doivent vérifier ces plateformes dans l'environnement adapté. Un build sur Linux ne valide pas une distribution Windows. Les commandes exactes de CI seront documentées quand leurs projets existent.

#### Migrations

Chaque migration a une stratégie d'évolution des données, une fenêtre de compatibilité et une procédure de retour. Privilégier ajouter → backfill par batch → basculer → retirer, plutôt que renommer/supprimer directement un champ consommé par un ancien client offline.

Les bases locales ont leurs propres versions. Une migration échouée ne doit pas effacer l'outbox ni simuler une première installation. Tester avec anciennes bases et opérations non acquittées.

#### Contrats et documentation

OpenAPI devient la source des détails HTTP exécutables ; `docs/API.md` explique leur sens. Conserver alignés codes d'erreur, noms d'états et exemples. Les ADR conservent la raison des choix ; ne pas réécrire un ancien choix comme s'il avait toujours été différent.

Mettre `CHANGELOG.md` à jour pour une livraison visible. `TASKS.md` ne contient de case cochée que pour un travail achevé avec contrôle effectué. Les métriques annoncées doivent comporter fixture, machine et version.

#### Validation de la contribution

Vérifier règles R1/R2/R3, isolation, limites de volume, erreurs récupérables et état hors ligne. Les tests requis sont ceux du changement : un correctif de conflit doit tester le conflit, un changement de disposition n'a pas besoin de dizaines de tests reproduisant son HTML ou ses widgets.


---

<a id="decisions"></a>

## docs/DECISIONS.md

### Registre des décisions

Une ADR est un choix daté avec contexte et conséquences. **Accepté — besoin utilisateur** ne veut pas dire que toutes les modalités d'implémentation sont validées. **Proposé** reste révisable. Ne pas renuméroter/supprimer un ancien choix ; le superseder si nécessaire.

#### ADR-001 — Windows et Android, offline-first

Statut : accepté — besoin utilisateur. Même compte PC/téléphone, consultation et éditions locales. Conséquence : SQLite, outbox durable, conflits et migrations locales à traiter comme fonctions centrales. Une simple application connectée sans stockage local ne satisfait pas le besoin.

#### ADR-002 — Stack Flutter / ASP.NET Core / PostgreSQL

Statut : proposé depuis la discussion antérieure. Flutter partage UI/logique entre plateformes ; API C# précédemment proposée ; PostgreSQL sert données relationnelles et queue. Conséquence : versions/libs à valider, prototype RAM obligatoire. Alternatives non retenues définitivement : native séparée, autre backend, autre stratégie locale. Décision Q01–Q04 avant scaffolding ; aucun transfert de Django du projet candidatures.

#### ADR-003 — Monolithe modulaire et queue PostgreSQL

Statut : proposé. Contrainte totale 1 Go RAM/4 vCPU, peu de processus initiaux. Une API, DB et ordonnanceur léger ; traitements lourds worker. Redis/broker/recherche distribuée ajoutés seulement si mesure en démontre le besoin. Coût : requêtes/indices de queue et contention à surveiller.

#### ADR-004 — Œuvre canonique et identités externes séparées

Statut : retenu comme principe de conception. Plusieurs catalogues décrivent la même œuvre ; titres ne sont pas des IDs. Conséquence : SourceWork, titres alternatifs, décisions de matching et redirections ; correction possible sans détruire les données personnelles.

#### ADR-005 — Type unique R1

Statut : accepté — règle utilisateur. Exactement un type manga/manhwa/manhua/autre ; genres et tags multiples séparés. Conséquence : mapping source versionné et conflits de type conservés avant choix canonique.

#### ADR-006 — MAX initial, puis dernière modification R2

Statut : accepté — règle utilisateur. Une correction descendante doit survivre. Conséquence : groupe d'initialisation distinct, journal de progression, anti-écho trackers. Stratégie précise de concurrence/timestamps proposée dans SYNC, à acter Q09/Q10.

#### ADR-007 — Révisions strictes et ambiguïtés temporelles

Statut : proposé. Révision commit-ordered par utilisateur pour change feed ; causalité avant timestamp non fiable. Concurrence indécidable → variantes et résolution. Conséquence : pas de promesse d'ordre réel entre deux appareils offline ; pas de feed fondé seulement sur timestamp ou séquence SQL pré-commit.

#### ADR-008 — Conservation RAW et transformations R3

Statut : accepté — demande de traçabilité utilisateur ; modalités proposées. RAW utile immuable, outputs et manifests versionnés. Hashs de champ évitent de recalculer une description si seul score a changé. Conséquence : stockage historique à mesurer ; exceptions de confidentialité, conditions source et rétention explicitement gérées.

#### ADR-009 — Worker = capacité de calcul abstraite

Statut : accepté — demande utilisateur. PC Windows actuel, VM/conteneur/VPS possibles. Serveur distribue jobs ; worker autonome après config initiale, arrêté/redémarré à volonté. Conséquence : HTTP scoped, leases/fencing, inputs/outputs versionnés ; pas de liaison DB directe.

#### ADR-010 — Idempotence de publication distincte du déterminisme

Statut : proposé pour corriger une ambiguïté de conception. Clé de calcul déduplique job, soumission stable déduplique écriture ; essais non déterministes distincts archivés. Conséquence : un run unique par attempt, un résultat accepté par job ; seed/config n'effacent pas les tentatives.

#### ADR-011 — Catalogue progressif et refresh ciblé

Statut : accepté — besoin et contrainte de ressources. Enrichissement par activité/batches, stale-while-revalidate ; refresh manuel prioritaire. Conséquence : last_checked distinct last_changed, jobs dédupliqués, quota respecté. Pas d'aspiration exhaustive par défaut.

#### ADR-012 — Images par références et cache

Statut : référence/métadonnées retenues ; conservation permanente ouverte. Fichiers de covers dominent le stockage ; URL, langue, volume et provenance gardés. Conséquence : image cassée possible, cache borné et fallback. Hash image seulement si contenu réellement récupéré, jamais hash d'URL présenté comme intégrité du fichier.

#### ADR-013 — Notes privées libres

Statut : accepté — vision future utilisateur. Note globale évolutive et notes spécifiques facultatives ; pas de commentaires sociaux ni obligation par chapitre. Conséquence : user_note, versions, frontière spoilers explicite ; la date de rédaction ne prouve pas le périmètre du contenu.

#### ADR-014 — Listes ordonnées et tiers personnalisables

Statut : accepté — vision future utilisateur. Ordre des tiers et items ; labels libres ; classement partiel ; Top100/contextes multiples. Modèle liste/tier/item proposé. Conséquence : signal ordinal contextualisé, absence d'évaluation inconnue, pas conversion automatique en note /10.

#### ADR-015 — IA différée et expérimentations mesurées

Statut : accepté — vision future, technique proposée. Baselines simples puis embeddings/LLM seulement si utiles ; snapshots, versions, outputs et metrics. Conséquence : aucun modèle imposé sur le serveur 1 Go ; qualité/provenance construite dès le catalogue.

#### ADR-016 — Anti-spoiler conservateur

Statut : proposé. Filtrer avant retrieval ; contenu sans frontière fiable exclu du mode strict. Notes globales et synopsis sources peuvent spoiler. Conséquence : moins de contexte mais promesse honnête ; absence de garantie absolue sur connaissance interne du LLM.

#### ADR-017 — Export et restauration avant exposition

Statut : proposé comme critère de livraison. Export privé distinct d'une sauvegarde serveur ; restore réel testé. Conséquence : backup externalisé, clés récupérables et suppression/rétention documentées.

#### ADR-018 — Capacités et conditions par fournisseur

Statut : proposé. Catalogues et trackers différents, quotas variables ; activation après vérification de docs/droits. Conséquence : adaptateur peut être read-only ; pas d'endpoint supposé ou d'aspiration massive non validée. Les références et limites de consultation sont dans SOURCES.

#### Modèle pour une nouvelle ADR

```text
ID — Titre
Date :
Statut : proposé / accepté / supersédé
Contexte et besoin :
Choix :
Options réellement examinées :
Raisons et preuves :
Conséquences et limites :
Validation ou décision par :
Liens tâches/tests :
```


---

<a id="open-questions"></a>

## docs/OPEN_QUESTIONS.md

### Questions ouvertes et choix de travail

Ne pas transformer les propositions ci-dessous en décisions validées. Les questions bloquantes concernent le premier code du sous-système, pas la rédaction des documents indépendants.

| ID | Sujet | Proposition de travail | Quand trancher |
| --- | --- | --- | --- |
| Q01 | Flutter Windows/Android | Conserver Flutter/Dart cité précédemment | Avant initialisation client |
| Q02 | API | Conserver ASP.NET Core/C# précédemment proposé | Avant initialisation backend |
| Q03 | DB serveur et accès SQL | PostgreSQL ; accès typé léger, ORM précis à choisir | Avant migrations |
| Q04 | SQLite client / état UI | SQLite et repository local ; wrapper/gestion d'état après petit prototype | Avant persistance client |
| Q05 | Authentification | Compte utilisateur, access/refresh tokens ; méthode d'inscription et récupération à choisir | Avant sync distante |
| Q06 | Chapitres fractionnaires/spéciaux | Décimal exact + label + scope ; incrément standard 1 configurable plus tard | Avant schéma progression |
| Q07 | Premier tracker | Choisir selon API/auth/droits et bibliothèque réelle ; pas selon popularité supposée | Avant premier connecteur |
| Q08 | Direction par tracker | Import et sync ; écriture seulement pour adaptateurs vérifiés et activés | Avant mise en service |
| Q09 | Dernière modification concurrente | Causalité d'abord ; temps externe fiable ensuite ; revue si indécidable | Avant moteur de sync |
| Q10 | Fin d'initialisation/MAX | Groupe explicite par import initial, fermé après validation ; sources suivantes = mises à jour | Avant fusion d'import |
| Q11 | Statuts de lecture | Planned/Reading/Paused/Completed/Dropped | Avant UI et mapping tracker |
| Q12 | Publication/type contradictions | OTHER/UNKNOWN possibles et sélection avec provenance | Avant catalogue |
| Q13 | Personnalisation listes | Plusieurs listes, tiers et ordre intra-tier ; capacité facultative | Avant phase préférences |
| Q14 | Top par tag dynamique ou manuel | Liste manuelle + filtre de contexte, vues dynamiques distinctes | Avant tops |
| Q15 | Distribution worker | Exécutable autonome .NET proposé, configuration initiale persistée ; modules IA séparés | Avant packaging |
| Q16 | Resource limits du worker | Un job en parallèle au début, budget mémoire configurable | Avant worker |
| Q17 | LLM/embeddings | Aucun modèle imposé ; commencer sans IA | Avant expérimentation |
| Q18 | Covers | URLs/métadonnées, cache borné ; permanence à décider | Avant cache images |
| Q19 | Historique/rétention RAW | Garder versions utiles et runs ; dédup par hash ; rétention à mesurer | Avant volume massif |
| Q20 | Scale/utilisateurs simultanés | 10 000 œuvres par bibliothèque, pas promesse de milliers de comptes concurrents | Avant charge production |
| Q21 | Hébergement/OS/domaines | Machine abstraite 1 Go/4 vCPU ; fournisseur non fixé | Avant déploiement |
| Q22 | Sauvegardes et recovery | Copie externe chiffrée ; RPO/RTO à fixer selon usage | Avant exposition |
| Q23 | Politique anti-spoiler | Mode strict excluant données sans frontière connue | Avant assistant |
| Q24 | Autorisations et collecte des sources | Vérification officielle par adaptateur, pas d'aspiration globale par défaut | Avant activation de source |
| Q25 | Mode sans compte dès première utilisation | Profil local préparé ; guest véritable non confirmé | Avant parcours d'accueil |
| Q26 | Description canonique | Sélection d'une source propre par langue avant synthèse multi-LLM | Avant choix automatique |
| Q27 | Conflits de notes/listes | Versionner et préserver variantes ; choix utilisateur si concurrence | Avant sync de ces objets |
| Q28 | Étendue du MVP commercialisable | Noyau bibliothèque/sync/import ; notes/tops séparés en phase suivante | Avant engagement de date |

#### Informations manquantes

Aucun dépôt GitHub cible, code existant, domaine, fournisseur d'hébergement, credentials, fichier CSV réel ou contrat fournisseur complet n'a été fourni pour cette livraison. La documentation ne prétend donc pas connaître leurs chemins, versions ou limites.

Les règles R1/R2 retrouvées viennent de l'historique ; R3 et le worker proviennent de la discussion fournie. L'ancien terme « temps strictement croissant » ne spécifie pas un algorithme d'horloge ; la proposition est explicite dans `SYNC.md`.

#### Procédure de décision

Pour chaque choix : objectif, options pertinentes, prototype si nécessaire, résultat et ADR. Enregistrer qui a décidé et la date. Aucun choix de projet voisin ne sert de validation implicite. Les décisions réversibles de détails peuvent être prises pendant la tâche ; ne pas interrompre le travail pour une valeur de pagination ajustable.


---

<a id="changelog"></a>

## CHANGELOG.md

### Changelog

Toutes les entrées décrivent une livraison réelle. Les versions documentaires ne représentent pas des versions d'application.

#### 0.1.0 — Documentation — 2026-10-07

##### Ajouté

- Spécification du gestionnaire Windows/Android offline-first.
- Règles de type unique, progression initiale MAX puis dernière modification.
- Architecture locale/serveur/worker et contrainte totale de production 1 Go/4 vCPU.
- Modèle catalogue multisource, bibliothèque privée, titres, provenance et transformations versionnées.
- Contrats de synchronisation, API, imports, matching et jobs.
- Vision des notes, tier lists personnalisées, tops, recommandations et RAG.
- Roadmap, backlog, conventions, tests, opérations, sécurité et mesures.
- Distinction des besoins confirmés, propositions et questions ouvertes.

##### État

Documentation uniquement. Aucun logiciel, connecteur actif ou environnement de production n'est annoncé comme livré.

#### À venir

Les prochaines versions devront mentionner les composants réellement développés, migrations, ruptures de contrat et procédures d'upgrade si nécessaires.


---

<a id="glossary"></a>

## docs/GLOSSARY.md

### Glossaire

| Terme | Sens dans ce projet |
| --- | --- |
| Œuvre / Work | Identité canonique du catalogue ; un type unique |
| Source | Fournisseur de catalogue et/ou tracker, capacités distinctes |
| SourceWork | Enregistrement externe identifié par source + external_id |
| Bibliothèque | Entrées privées d'un utilisateur, pas catalogue global |
| LibraryEntry | Relation privée/provisoire avec progression et statut |
| Entrée provisoire | Titre/progression consultables avant matching canonique |
| Progression | Position personnelle de lecture |
| Sortie / release | Chapitre/volume publié observé ; distinct de progression |
| Scope de numérotation | Convention/édition dans laquelle positions sont comparables |
| Initialisation | Agrégation baseline limitée d'une nouvelle entrée |
| MAX initial | Plus grand chapitre comparable avant fermeture baseline |
| Dernière modification | Changement ordonné après initialisation ; peut réduire valeur |
| Révision | Ordre logique serveur, pas une heure réelle mondiale |
| Causalité | Un changement est construit après connaissance d'un précédent |
| Outbox | Opérations locales durables à envoyer/rejouer |
| Tombstone | Preuve versionnée de suppression pour autres appareils |
| Curseur | Position opaque dans un feed/pagination autorisé |
| Bootstrap | Chargement initial cohérent d'une projection distante |
| Snapshot | Ensemble figé/versionné d'entrées réellement utilisées |
| RAW | Données source utiles immuables, avant transformations |
| Observation | Vérification/fetch dans le temps, même si contenu inchangé |
| Hash | Empreinte d'octets définis ; intégrité/identité, pas vérité |
| Pipeline | Suite de transformations avec versions/config |
| Run | Exécution concrète avec inputs, outputs et environnement |
| Manifest | Description versionnée des éléments nécessaires au replay |
| Processed | Sortie dérivée distincte du RAW |
| Selected | Candidat actuellement utilisé avec règle et raison |
| Provenance | Liens résultat → traitements → entrées → sources |
| Idempotence | Répéter une opération ne double pas son effet publié |
| Déterminisme | Même calcul/environnement donne même résultat selon garantie |
| Reproductibilité | Possibilité de rejouer exactement ou sous tolérance explicite |
| Seed | Paramètre de hasard contrôlé ; insuffisant seul pour tout replay |
| Matching | Proposition/confirmation d'identité entre enregistrements |
| Fusion | Réunion de deux identités canoniques ; différente d'un binding |
| Score | Valeur de ranking technique ; pas forcément probabilité |
| Worker | Exécuteur interchangeable de jobs compatibles |
| Job | Travail durable attribué par serveur |
| Lease | Droit temporaire de travailler/rendre un job |
| Heartbeat | Renouvellement/confirmation périodique de présence |
| Fencing | Invalidation des anciens détenteurs par génération/token |
| Dead-letter | Job non retraité automatiquement après échecs bornés |
| Batch | Lot borné, dimensions temps/éléments/octets à préciser |
| Stale-while-revalidate | Afficher l'existant, rafraîchir en arrière-plan |
| Tier list | Liste avec catégories ordonnées et items ordonnés |
| Top / liste classée | Liste de rangs sans catégories imposées |
| Tag | Descripteur d'œuvre, canonique ou personnel selon propriétaire |
| Note globale | Texte privé libre, sans plage obligatoire |
| Note spécifique | Texte privé situé sur position/plage |
| Frontière de spoiler | Maximum de contenu révélé explicitement documenté |
| Embedding | Représentation vectorielle versionnée d'un contenu |
| RAG | Retrieval de contexte puis réponse générée ancrée dans ces données |
| RPO | Perte de données temporelle maximale visée après incident |
| RTO | Délai de remise en service visé |
| ADR | Enregistrement d'une décision d'architecture |
| MVP | Première livraison utile, pas totalité de vision future |


---

<a id="sources"></a>

## docs/SOURCES.md

### Sources et limites de vérification

#### Source des besoins

Discussion utilisateur fournie dans cette conversation : refresh manuel, notes globales/spécifiques, classement personnalisable, provenance RAW/processed/selected, hashes, seed/reproductibilité et worker portable autonome. Contexte antérieur retrouvé : Windows/Android, offline-first, 10 000 œuvres, rôle USER unique, R1/type unique, R2/MAX initial puis dernière modification, production 1 Go RAM/4 vCPU.

La stack Flutter/ASP.NET Core/PostgreSQL est une proposition antérieure de l'assistant ; validation explicite non retrouvée. Aucune information des projets de candidatures/OBD/navigateur n'est importée comme décision de ce projet.

#### Références techniques consultées le 7 octobre 2026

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

#### Checklist par adaptateur

Noter date de vérification, docs/schema version ou hash, auth/scopes, pagination, IDs, champs de liste/progression, timestamp/revision de modification, labels de numérotation, rate limits/headers, 429/backoff et conditions de conservation/cache. Tester avec compte de test autorisé ; stocker fixtures redactées.

L'existence d'une API publique ne signifie pas autorisation de reconstruire un catalogue exhaustif ou concurrent. Identifier la portée autorisée avant un gros backfill ; le catalogue progressif peut commencer sur les œuvres réellement utilisées. Toute impossibilité devient une capacité d'adaptateur explicite, pas une implémentation contournant les restrictions.

#### Valeurs illustratives

Tailles texte/covers sont calculs d'ordre de grandeur, pas mesures de catalogue réel. Quotas, TTL, seuils de matching, budgets processus, benchmarks et RPO/RTO proposés doivent être mesurés/actés. Les nombres de jobs réalisés cités dans la discussion étaient des exemples, pas des résultats de ce projet.

#### Maintien

Actualiser ce fichier et l'adaptateur lorsque docs changent. Ne pas parcourir Internet pour remplacer les besoins utilisateur ; seuls contrats fournisseurs/versions externes exigent nouvelle vérification. Les liens source sont utiles à la revue mais les versions/manifests utilisés doivent aussi rester récupérables pour replay.
