# Backlog opérationnel

## Priorité actuelle — 21 octobre 2026

CI distante, contrôles de synchronisation restants, puis catalogue/matching et premier tracker vérifié, avec incréments testables et preuves documentées. VPS et envoi d’e-mails externes après le MVP, explicitement non prioritaires. La configuration SMTP/API et Mailpit déjà livrée reste maintenue par les régressions locales ; pas de nouveau chantier de production dans cet incrément. Les sections datées ci-dessous conservent l’historique ; les ajouts les plus récents précisent l’état courant.

## État au 7 octobre 2026

Documentation initiale produite. Aucun développement applicatif commencé. Statuts : `TODO`, `BLOCKED_DECISION`, `IN_PROGRESS`, `DONE`. Les questions bloquent seulement leurs tâches dépendantes. Priorités P0 socle/garantie, P1 MVP utile, P2 enrichissement, P3 vision future.

Le prochain incrément recommandé est le choix du socle et une tranche verticale locale : afficher une entrée → modifier une progression → persister → redémarrer. Le test de concurrence sync doit arriver avant d'intégrer plusieurs trackers.

## Mise à jour du 20 octobre 2026

Stack Flutter/SQLite/ASP.NET Core/PostgreSQL validée par l’utilisateur ; ADR-002 mise à jour. BAS-001 reste partielle : versions, bibliothèques et choix du worker à établir. Aucun projet applicatif créé ni compilé.

Contrôle de l’environnement : `dotnet` introuvable ; `flutter --version` échoue avec une erreur `bash\r`, la commande pointant vers un SDK Windows monté. Les compilations Windows et Android ne sont donc pas vérifiées. Prochaine étape : disposer des SDK utilisables, épingler les versions puis initialiser les projets. Le worker peut être traité séparément du premier incrément local.

## Réalisé

- [x] DOC-001 — Créer les sept fichiers racine et les documents métier/techniques détaillés.
- [x] DOC-002 — Séparer contraintes confirmées, propositions et questions ouvertes.
- [x] DOC-003 — Vérifier cohérence, liens, exemples et couverture ; produire archive finale. Contrôle documentaire : 26 fichiers, 29 liens locaux valides, 7 exemples JSON valides et clôture des blocs de code vérifiée. Archive contrôlée par comparaison des octets avec les fichiers sources.

## Socle — P0

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| BAS-001 IN_PROGRESS | Acter client/API/DB/worker et versions | Q01–Q04/Q15 | ADR avec choix, versions, raisons ; pas de validation inventée |
| BAS-002 IN_PROGRESS | Initialiser dépôt et arborescence minimale | BAS-001 | Projets compilables, README commands réelles, secrets exclus |
| BAS-003 DONE | Configuration exemple et validation startup | BAS-002 | Variables documentées ; startup refuse secret manquant en prod |
| BAS-004 DONE | CI format/analyse/build/tests | BAS-002 | Échec observable, jobs adaptés Windows/Android/.NET |
| BAS-005 IN_PROGRESS | Contrats versionnés et conventions erreurs | BAS-002 | Schémas API/job/opération validés sur fixtures |
| BAS-006 TODO | Fixture 10 000 entrées et corpus matching | Aucun | Seed/version/hash ; homonymes, alts, erreurs et progressions |
| BAS-007 TODO | Prototype budget production 1 Go total | BAS-002/003 | API + DB + ordonnanceur sous charge, RSS/OOM/WAL consignés |

## Bibliothèque locale — P0/P1

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| LOC-001 DONE | Schema SQLite et migrations locales | BAS-001, Q06/Q11 | Contraintes type/progress ; migration sans effacer outbox |
| LOC-002 DONE | Repository et query paginée locale | LOC-001 | 10 000 entrées sans chargement images massif |
| LOC-003 DONE | Ajout manuel/provisoire et fiche | LOC-002 | Titre requis, type unique si canonique, missing fields gérés |
| LOC-004 DONE | Saisie progression, +/− et status | LOC-003, DOMAIN | Baisse acceptée, NULL distinct de 0, erreurs visibles |
| LOC-005 DONE | Transaction projection + outbox | LOC-004, BAS-005 | Crash après commit : saisie et opération toujours présentes |
| LOC-006 IN_PROGRESS | Recherche titres/alt titles normalisée | LOC-002, BAS-006 | Accents/variantes, homonymes non fusionnés, p95 mesuré |
| LOC-007 IN_PROGRESS | UI bibliothèque Windows/Android | LOC-002/004 | Responsive, clavier/tactile, états vide/offline |
| LOC-008 TODO | Cache cover borné + fallback | LOC-007, Q18 | Cache plafonné ; URL cassée non bloquante |

## Identité et synchronisation — P0

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| SYN-001 IN_PROGRESS | Acter ordre/concurrence R2 et init | Q09/Q10 | Exemples et tests attendus validés ; timestamps ambigus explicites |
| SYN-002 IN_PROGRESS | Auth et sessions/appareils | BAS-003, Q05 | Isolation, rotation/revocation, stockage tokens sécurisé |
| SYN-003 IN_PROGRESS | Schema library/history/operations/feed | SYN-001, BAS-005 | État + opération + événement atomiques |
| SYN-004 IN_PROGRESS | Push idempotent par UUID/hash | SYN-002/003 | Retry même effet ; UUID autre payload refusé |
| SYN-005 IN_PROGRESS | Change feed commit-ordered et pull | SYN-003 | Deux commits inversés ne provoquent aucune omission |
| SYN-006 IN_PROGRESS | Snapshot bootstrap paginé cohérent | SYN-005, BAS-007 | Pages à révision R puis delta > R ; mémoire bornée |
| SYN-007 IN_PROGRESS | Engine client push/pull et retry | LOC-005, SYN-004/005 | Transport coupé puis reprise ; accusés partiels corrects |
| SYN-008 IN_PROGRESS | Conflits et replay projection optimiste | SYN-001/007 | Variantes conservées ; pas d'écrasement saisie pending |
| SYN-009 IN_PROGRESS | Tombstones et cursor expiration | SYN-005/007 | Ancien appareil ne ressuscite pas entrée supprimée |
| SYN-010 IN_PROGRESS | Tests réels deux appareils | SYN-006–009 | 80→20, horloge fausse, outbox durable et convergence |

## Catalogue et matching — P1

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

## Imports et exports — P1

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| IMP-001 IN_PROGRESS | Parser CSV robuste et preview | LOC-001, IMPORT_EXPORT | UTF-8/BOM/quotes/multiline ; title+chapter suffisant |
| IMP-002 IN_PROGRESS | Mapping/validation/modes d'import | IMP-001, SYN-001 | Champs vides exacts ; mode initial différent update |
| IMP-003 IN_PROGRESS | Batches persistés et reprise | IMP-002, CAT-005 | Chaque ligne comptée ; arrêt après commit sans doublon |
| IMP-004 IN_PROGRESS | Baseline MAX puis replay opérations | IMP-003, SYN-003/008 | Initial 30/50→50, correction ultérieure 20 conservée |
| IMP-005 IN_PROGRESS | UI progression/bilan/cancel partiel | IMP-003, CAT-006 | App navigable ; lignes déjà appliquées visibles |
| IMP-006 DONE | Export CSV réversible et sûr tableur | IMP-002 | Escaping, decimals, Unicode, roundtrip |
| IMP-007 IN_PROGRESS | Export privé structuré et restauration | IMP-006, SYN-002 | Manifest/checksums ; aucun token/autre compte |
| IMP-008 IN_PROGRESS | Benchmark import 10 000 lignes | IMP-003–005, BAS-006/007 | Temps/RAM/erreurs/compteurs enregistrés |

## Sources et trackers — P1/P2

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| EXT-001 DONE | Choisir et vérifier premier provider | Q07/Q08/Q24 | Auth, droits, quotas, scopes, champs et capacité documentés |
| EXT-002 TODO | Interface d'adaptateur + fixtures | EXT-001, BAS-005 | Catalogue et progression distingués ; caps vérifiées |
| EXT-003 TODO | Connect/renew/disconnect sécurisé | EXT-002, SYN-002 | Token non exposé ; state/redirect vérifiés si OAuth |
| EXT-004 IN_PROGRESS | Import tracker initial + pagination | EXT-003, IMP-004 | MAX seulement baseline ; corpus/résumé complet |
| EXT-005 IN_PROGRESS | Sync ordinaire entrante/sortante | EXT-004, SYN-008 | Correction descendante ; écrire seulement binding confirmé |
| EXT-006 IN_PROGRESS | Anti-écho et timestamp manquant | EXT-005 | Réimport inchangé ne devient pas « nouvelle modification » |
| EXT-007 TODO | Refresh ciblé et bouton prioritaire | CAT-008, WRK-001 | Job actif dedup ; quotas/401/429 ; ancienne fiche visible |
| EXT-008 TODO | Deuxième provider via même contrat | EXT-006/007 | Tests spécifiques ; pas promesse mêmes capacités |

## Queue et worker — P0 fondations, P2 distribution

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

## Notes et listes — P2

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| PREF-001 TODO | Notes globales/spécifiques et versions | SYN-008, Q27 | Global sans chapitre ; plages valides ; private |
| PREF-002 TODO | Éditeur local/autosave/historique | PREF-001, LOC-005 | Reprise après crash ; variantes concurrentes préservées |
| PREF-003 TODO | Listes/tiers/items et moves | SYN-008, Q13/Q14 | Ordre tiers + items ; labels indépendants ; plusieurs listes |
| PREF-004 TODO | UI grands tiers + Top100/contextes | PREF-003 | Virtualisation, tactile/clavier, classement facultatif |
| PREF-005 TODO | Sync et export notes/listes | PREF-002/004, IMP-007 | Pas de déplacement/texte perdu en concurrence |

## Recommandations et RAG — P3

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| AI-001 TODO | Snapshot préférences et benchmark | PREF-005, CAT-007 | Inputs/révisions/seed/hash, privacy, split temporel |
| AI-002 TODO | Baseline filtres + ranking expliqué | AI-001 | Reasons réelles, non classé inconnu, comparaison versions |
| AI-003 BLOCKED_DECISION | Choisir embeddings/modèle et budget | Q17, AI-002 | Mesures CPU/RAM/stockage/coût ; pas sur prod 1 Go |
| AI-004 TODO | Index retrieval privé versionné | AI-003, Q23 | user filter avant retrieval, invalidation versions |
| AI-005 TODO | RAG notes avec frontière spoilers | AI-004, PREF-001 | Unknown/global exclus mode strict, citations réelles |
| AI-006 TODO | Replay/evaluation/mise à jour consentie | AI-005 | Pas d'écriture libre agent ; limites LLM documentées |

## Exploitation — à livrer avant exposition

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

## Comment clore une tâche

Ajouter date, commit/PR si existant, contrôles effectués et limitation restante dans une ligne de preuve. Remplacer état par DONE uniquement après acceptance. Une tâche bloquée a un motif spécifique ; aucun « done » générique sur toute une phase.

## Dépendances à respecter

Le worker lourd peut attendre, mais provenance/queue minimale nécessaires aux imports ne doivent pas attendre des mois. Les notes peuvent être développées avant un deuxième tracker si le noyau converge ; le RAG dépend de notes fiables. La release MVP ne suppose pas que toutes les lignes de ce backlog futur soient terminées.

## Initialisation du 20 octobre 2026

Client Flutter 3.27.0 généré pour Windows/Android dans `apps/client`, API ASP.NET Core minimale dans `backend/src/Api`, SDK .NET 9.0.122 épinglé. BAS-002 reste en cours : builds Windows/Android, bibliothèque locale, worker et intégration DB non réalisés. L’accès aux SDK depuis cette session nécessite l’autorisation d’écriture des caches hors dépôt. Le diagnostic antérieur « outils absents » est supersédé : les deux SDK sont maintenant présents.

Contrôles exécutés : `flutter analyze` sans problème ; `flutter test` : 1 test généré réussi ; `dotnet build backend/src/Api/Api.csproj` : réussi, 0 avertissement et 0 erreur. Aucun build Android/Windows ni test de persistance effectué.

## Mise à niveau outillage du 20 octobre 2026

Flutter 3.47.7 / Dart 3.13.5 vérifiés après `flutter upgrade`. Corrections SDK 36, Build Tools 28.0.3, licences Android et mesa-utils rapportées par l’utilisateur et documentées dans `docs/DEVELOPMENT_SETUP.md`. Le wrapper du projet reste à Gradle 8.3 avec AGP 8.1.0 ; migration coordonnée requise avant validation Java 21 / API 36. Aucun build APK/Windows ni nouveau test Flutter annoncé comme réussi à cette étape.

Contrôle : `flutter doctor -v` exécuté avec succès, aucun problème détecté ; plateforme android-36, Build Tools sélectionnés 34.0.0, Java 21.0.3. `git diff --check` réussi.

## Migration Android vérifiée le 20 octobre 2026

Branche `fix/compatibilite-android` : modèle Flutter 3.47.7 repris en Kotlin DSL, Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0 et bytecode Java/Kotlin 17 avec JDK 21. Heap Gradle 1024 Mo, metaspace 512 Mo, un worker, daemon persistant désactivé pour le WSL 4 Go sans swap. Premier essai avec le plafond initial de 4 Go : daemon disparu, cause mémoire plausible mais non prouvée. Tentatives interrompues lors des reprises de session non comptées comme réussies.

Preuves : analyse Flutter sans problème, 1 test généré réussi ; build APK debug réussi en 247,7 s avec les limites finales. APK local `apps/client/build/app/outputs/flutter-apk/app-debug.apk`, non versionné. Build Tools 36.0.0 installés par le build. `git diff --check` réussi. BAS-002 reste en cours : Windows et exécution sur appareil, intégration DB et worker non vérifiés/livrés. SQLite et le parcours 30 → 20 restent à implémenter.

## Recette du socle sur cibles réelles — 20 octobre 2026

Branche `chore/verification-cibles`. RAM WSL vérifiée : 7,8 Gio au total, environ 5,7 Gio disponibles au début du contrôle, sans swap. Limites Gradle conservées à 1 Go et un worker.

- Android : Samsung SM-N986B autorisé dans ADB Windows (utilisation confirmée par l’utilisateur), APK debug installé avec succès ; lancement MainActivity `Status: ok` ; compteur observé à 0 puis 1 après appui sur Increment. Pas d’appareil visible dans ADB WSL ; aucun transfert USB vers WSL effectué.
- Windows : SDK Windows aligné sur Flutter 3.47.7 / Dart 3.13.5 ; Visual Studio Build Tools 2022 17.14.16 et SDK Windows 10.0.26100.0 détectés. Build debug Windows réussi en 75,9 s dans une copie temporaire locale. Avertissement MSB8029 sur le dossier temporaire consigné dans le guide d’outillage.
- Périmètre : recette du compteur généré et compilation des cibles ; bibliothèque SQLite, synchronisation, CI, worker et distribution release restent à réaliser. BAS-002 reste en cours selon ses critères complets. Aucun résultat de test métier ajouté artificiellement.

Contrôle de lancement Windows : fenêtre `manga_management` présente, application répondante après 5 s, fermeture normale avec code 0. Contrôle documentaire : `git diff --check` réussi.

## Bibliothèque locale v1 — 20 octobre 2026

Branche `feat/bibliotheque-locale`. Choix d’implémentation documentés dans ADR-019 (pas de validation utilisateur spécifique inventée) : sqlite3 3.7.1, accès natif dans un isolate, path_provider pour le dossier privé, profils d’installation locaux, progression en millièmes exacts et cinq statuts. Les aspects client nécessaires de BAS-001 sont résolus ; le worker et l’accès SQL serveur ne bloquent pas ce parcours local.

- LOC-001 : schéma v1, contraintes type/statut/progression, réouverture préservant profil/outbox/séquence ; base future refusée sans effacement. Il n’existe pas encore de migration v1 vers une version ultérieure.
- LOC-002 : repository typé, pagination par curseur limitée à 50 (maximum 100), une seule page en UI ; fixture synthétique 10 000 entrées et deux pages disjointes, aucune image chargée. Recherche simple LIKE paramétrée, sans normalisation des accents ni titres alternatifs : LOC-006 reste TODO.
- LOC-003/004 : ajout privé provisoire, fiche éditable, type unique saisi, statut, progression inconnue distincte de 0, décimales et baisse acceptées, boutons +1/−1, erreurs visibles et saisies conservées. Les entrées ne créent aucune œuvre canonique ; aucun rapprochement par titre.
- LOC-005 : projection, journal local versionné, hash, résultat initial et séquence committés ensemble ; rollback simulé sur erreur outbox, retry idempotent et révision locale dépassée testés. Reste IN_PROGRESS car le raccordement au contrat réseau BAS-005, les accusés et le replay serveur ne sont pas livrés.
- LOC-007 : bibliothèque, recherche, navigation par pages, états vide/erreur/chargement, formulaire et boutons Material Windows/Android. Reste IN_PROGRESS pour recette étendue clavier/accessibilité et comportement après sync réelle. Aucun écran de compte ou bouton de sync fictif.

Contrôles : formatage Dart et analyse sans problème ; 8 tests réussis sous WSL, et les mêmes 8 sous Windows sur de vrais fichiers SQLite temporaires. Fixture 10 000 entrées : première page de 50 mesurée une fois à 11 ms sous WSL et 18 ms sous Windows (runtime de test, pas un p95 ni une mesure de téléphone). Build APK debug réussi en 115,3 s (Android Platform 35 et CMake 3.22.1 installés automatiquement selon les dépendances) ; build debug Windows réussi en 74,4 s dans une copie locale temporaire sans caches WSL. Avertissement MSB8029 lié au dossier temporaire Windows, sans échec. Fenêtre Windows répondante après 5 s et fermeture normale, code 0.

Limites : aucune authentification, synchronisation, import/export, suppression, catalogue distant ou sauvegarde. La base locale n’est pas chiffrée par l’application. Le contrat du journal local n’est pas envoyé tel quel au futur serveur. Aucun test de restauration ni simulation de panne électrique réelle ; le rollback et la réouverture sont vérifiés avec SQLite réel. Les artefacts de compilation et données de test restent hors Git.

Recette sur Samsung SM-N986B via ADB Windows : installation réussie, création de l’entrée synthétique `Lecture test locale` au chapitre 30, correction à 20 puis arrêt forcé et relance du processus ; l’interface affiche toujours `Chapitre 20`. Cette entrée test reste visible pour revue. Aucun effacement des données ni modification des réglages réseau du téléphone. L’outbox n’a pas été envoyée. Les preuves unitaires réelles de rollback et d’outbox complètent cette recette UI.

## Décision de concurrence — 20 octobre 2026

SYN-001 IN_PROGRESS : dernière modification gagnante confirmée par l’utilisateur, sans résolution manuelle obligatoire de progression, avec historique borné (ADR-020). Proposition : 1 000 opérations par compte, plafond configurable ; recours à la réception initialement proposé puis retiré : seule la date de modification détermine le gagnant, jamais l’envoi/réception. Dates absentes, égales ou incohérentes à définir. Périmètre du plafond, fiabilité des dates et Q10 à finaliser. Aucun moteur de sync, historique UI ou benchmark livré. Contrôles documentaires uniquement ; les tests applicatifs ne sont pas relancés pour ce changement.

Précisions utilisateur : le gagnant dépend de la date de modification, jamais de l’envoi/réception ; la proposition de recours à la réception est retirée. E-mail/mot de passe et Google confirmés pour la connexion (ADR-021) ; SYN-002 reste TODO, aucune authentification implémentée. Dates ambiguës et modalités de compte restent à définir.

Confirmation Q10 — 20 octobre 2026 : MAX une seule fois par entrée, puis sources ultérieures selon date de modification. Ajout et corrections manuels autorisés (ADR-022). SYN-001 reste IN_PROGRESS : dates ambiguës et clôture technique du groupe à spécifier. Contrôle documentaire : diff relu et `git diff --check` ; aucun test applicatif relancé ni nouvelle fonctionnalité annoncée.

Décision import sans date — 20 octobre 2026 (ADR-023) : premier import des nouvelles entrées selon MAX comparable ; import ultérieur conservant l’existant, avec choix manuel des valeurs à appliquer. IMP-001/002 restent TODO ; formats utilisateur à recevoir avant définition des mappings et fixtures. Aucun parser ni test d’import livré. Contrôles : relecture du diff et `git diff --check`, sans test applicatif pour cette modification documentaire.

Analyse des formats reçus — 20 octobre 2026 : sept échantillons privés examinés en lecture seule (CSV, TXT délimité, JSON Comick, XML MAL manga/anime, JSON GDPR AniList). Voir docs/IMPORT_FORMATS.md. IMP-001/002 restent TODO ; codes numériques et sémantique des dates à vérifier. Aucun import applicatif ni test de parser livré. Contrôles : parsing des structures avec Python standard, relecture et `git diff --check`. Les données privées et la modification utilisateur de `.gitignore` sont exclues du commit.

## Après le MVP — Extension anime confirmée le 20 octobre 2026

ADR-024 : fonctionnalité future confirmée, différée après le MVP. Les tâches ANI ci-dessous restent TODO mais ne sont ni actives ni bloquantes pour le MVP ; aucune dépendance du MVP ne doit pointer vers elles.

| ID / état | Travail concret | Dépendances | Acceptation |
| --- | --- | --- | --- |
| ANI-001 TODO | Définir type anime, unités et identités ; migration SQLite/contrats | LOC-001, BAS-005 | Migration préservant mangas et outbox ; IDs MAL anime/manga distincts ; épisodes jamais convertis en chapitres |
| ANI-002 TODO | Ajout et édition locale anime, progression en épisodes | ANI-001, LOC-003/004 | Libellés adaptés, baisse et réouverture durables, hors ligne |
| ANI-003 TODO | Parser MAL anime et preview d’import | ANI-001, IMP-001/002 | Fixtures synthétiques, my_watched_episodes distinct de series_episodes, dates absentes selon ADR-023 |
| ANI-004 TODO | Contrôles unités/identité et convergence anime | ANI-002/003, SYN-007 | Anime et manga homonymes distincts ; retry, import initial, correction descendante et reprise vérifiés |

Contrôles de cette décision documentaire : relecture du diff et `git diff --check`. Aucun test applicatif, migration ou build anime exécuté ; données privées et modification utilisateur de `.gitignore` exclues du commit.

Priorité MVP précisée par l’utilisateur : les animes sont différés après le MVP. Les enums et besoins courants restent centrés manga ; les contrats anime sont des notes futures. Contrôles : relecture et `git diff --check` ; aucun changement applicatif ni test/build exécuté.

## Socle serveur MVP — 20 octobre 2026

Branche `feat/socle-serveur-mvp`, ADR-025. PostgreSQL 16 réel, accès Npgsql 9.0.5, migration SQL embarquée avec verrou et checksum. Les clients Flutter et leurs bases locales restent inchangés.

- BAS-003 DONE : exemple de configuration, guide de lancement, validation des credentials au startup ; refus des e-mails non vérifiés et de PostgreSQL sans TLS vérifié hors Development. La configuration Compose est validée ; pas de déploiement de production.
- BAS-005 IN_PROGRESS : OpenAPI de la tranche identité, JSON Schema SET_PROGRESS et fixture synthétique ; schémas d’import/job/CREATE/suppression/bootstrap restants. `sync_enabled=false`, aucun endpoint push/pull livré.
- SYN-002 IN_PROGRESS : inscription/login e-mail en Development, sessions par appareil, renouvellement sous verrou, détection de réutilisation et révocation, me et liste paginée/révocation des appareils. Google côté serveur avec validation officielle et nonce, désactivé sans audiences configurées. Confirmation/récupération e-mail, liaison des identités, parcours Google réel et UI/stockage sécurisé Flutter restent à livrer.
- BAS-001/002 restent IN_PROGRESS ; BAS-004 et SYN-003 restent TODO : pas de CI, schéma library/history/feed, moteur de sync ou worker livrés. Q03 est résolue pour cet accès SQL initial, les dates ambiguës de SYN-001 restent à définir.

Preuves : 20 tests xUnit réussis sur PostgreSQL isolé (aucun ignoré), avec HTTP ASP.NET Core, isolation A/B, expiration/révocation, rotation concurrente, lockout, persistance sur nouveau host, pagination et contrats. Démarrage Kestrel réel : commande CLI --migrate réussie, /health/ready OK et /v1/me anonyme refusé. Build .NET et formatage vérifiés ; configuration Compose et `git diff --check` validés. Audit NuGet des dépendances directes/transitives : aucun package vulnérable signalé par les sources consultées.

Limites : tests et démarrage exécutés sous Linux ; aucun nouveau contrôle Windows/Android, client inchangé. Google réel non testé : identités synthétiques injectées seulement dans le host de test ; vérificateur réel testé sur jeton malformé/configuration absente. Pas d’e-mail envoyé ni de base de production, purge planifiée, sauvegarde restaurée, charge/RAM ou convergence multi-appareils validées. Le budget de production 1 Go reste à mesurer. Guide reproductible : backend/README.md du dépôt parent. Les conteneurs et secrets de test sont jetables et hors Git.

## Synchronisation serveur — 21 octobre 2026

ADR-026, branche feat/synchronisation-mvp. Socle précédent revalidé : 20 tests. Nouveau total : 30 tests PostgreSQL réels réussis, puis CLI migration/Kestrel vérifiés. Migration 002, push par appareil, reçus idempotents, fusion par champ et date, feed ordonné au commit, snapshots stables, tombstones/restauration, historique privé limité à 1 000. Test de 1 004 updates avec purge et conservation des reçus ; pas de mesure p95/RAM de production. SYN-003/004/005/006/009 livrés au périmètre serveur initial ; recette client/deux appareils (SYN-007/008/010) et compaction/rétention restent à finir. Aucun tracker, import ou compte Google réel testé. Les dates égales ont un départage stable et les dates incohérentes un rejet visible (détails agent révisables, pas une nouvelle validation utilisateur inventée).

## Client connecté — 21 octobre 2026

ADR-027 et docs/CLIENT_SYNC.md. Connexion e-mail, coffre sécurisé, bases isolées compte/serveur, copie locale explicite, migration SQLite v1 → v2, transport stable, ack/feed atomiques, bootstrap reprenable, retry et refresh sérialisés. Recherche/édition locales maintenues, suppression et historique paginé avec reprise manuelle d’une valeur. LOC-005 DONE au périmètre livré ; SYN-007/008 restent IN_PROGRESS pour recette étendue, SYN-010 reste TODO pour deux appareils physiques.

Preuves : analyse Flutter sans problème ; 21 tests locaux réussis et un test Flutter connecté réel HTTP/Kestrel/PostgreSQL, avec deux SQLite distincts, coffre synthétique, correction 80 → 20 et perte de réponse après commit. Les 30 tests backend restent réussis. APK debug compilé (premier essai 78 s, second 30 s). Les tests ne prétendent pas vérifier le coffre natif ou la convergence UI sur téléphone/PC. Aucun vrai compte Google, e-mail externe ni import de fichiers privés effectué. Windows : analyse et les mêmes 21 tests réussis ; build natif échoué sur atlstr.h absent (composant C++ ATL requis par le plugin). Tentative d’ajout ciblé sans redémarrage : installateur Visual Studio code 5007, aucun succès annoncé. Pré-requis à installer/vérifier avant la recette Windows finale ; limites de production et de rétention restent documentées.

## Imports locaux MVP — 21 octobre 2026

Branche `feat/imports-mvp`, ADR-028, voir docs/CLIENT_IMPORTS.md. TXT/CSV, Comick JSON/CSV et MAL manga : aperçu paginé, mapping, choix explicite des remplacements, association manuelle, MAX initial seulement, journal immuable des lignes normalisées et lots transactionnels de 100 reprenables. Export CSV versionné réversible et neutralisation des formules. GDPR AniList reste en revue ; anime refusé. Migration SQLite v2 → v3 sans effacer les commandes.

35 tests Flutter passent, analyse sans problème ; 30 tests serveur et test HTTP réel à deux SQLite passent, y compris import puis baisse choisie à 20. Échantillons privés vérifiés en lecture seule : aucun import dans un compte ni contenu privé committé. Fixture 10 000 : 100 lots, 12,1 s dans le dernier essai avec compilation Android concurrente, SQLite 21,8 Mo et RSS observé après traitement 228 Mo ; pas un pic, un p95 ou une mesure téléphone.

IMP-006 DONE au format livré ; IMP-001/002/003/004/005/008 restent IN_PROGRESS pour critères élargis (catalogue/matching, édition des lignes invalides, export de bilan, source RAW complète et recette native/RAM cible). IMP-007 reste TODO : le CSV ne restaure pas l’historique ou les journaux. Les associations de références et imports restent locaux ; pas de synchronisation de catalogue prétendue.

Compilation APK debug avec le sélecteur natif réussie (172,1 s au premier passage). Windows reste bloqué par ATL manquant ; sélection/sauvegarde natives et import sur appareil physique non vérifiés dans cet incrément.

## CI préparée — 21 octobre 2026

Branche `chore/ci-mvp`, basée explicitement sur `feat/imports-mvp`. Workflow à trois jobs .NET/Android/Windows, dépendances verrouillées, actions épinglées, contrôles de formatage/analyse/tests/build et convergence HTTP réelle. YAML vérifié localement ; commandes locales réussies selon les preuves ci-dessus, dernière compilation APK en 33,2 s. BAS-004 reste IN_PROGRESS : aucun push ni run GitHub effectué, Windows local bloqué sur ATL manquant. Voir docs/CONTINUOUS_INTEGRATION.md.

## Blocage Windows levé — 21 octobre 2026

Branche `docs/verification-windows`, basée sur `chore/ci-mvp`. Après installation d’ATL par l’utilisateur : composant détecté via vswhere ; Flutter Windows 3.47.7 / Dart 3.13.5, dépendances verrouillées, analyse sans problème et 35 tests réussis. Import synthétique de 10 000 lignes en 10 251 ms, SQLite 21 848 064 octets et RSS observé après traitement 180 903 936 octets (pas de pic/p95). Compilation Windows debug réussie en 86,2 s ; fenêtre présente et répondante après cinq secondes, fermeture normale code 0. Avertissements MSB8029 liés à la copie temporaire, sans erreur ATL.

L’ancien statut de blocage décrit les essais précédents et est remplacé par cette vérification ; aucun code applicatif modifié. Détails et chemin de l’exécutable dans docs/DEVELOPMENT_SETUP.md. Le coffre natif, les dialogues de fichiers et la convergence réelle Windows/Android restent à exercer ; la CI distante n’a pas été déclenchée et BAS-004 reste IN_PROGRESS.

## Sauvegarde privée restaurable — 21 octobre 2026

Branche `feat/sauvegarde-restauration`, basée explicitement sur `docs/verification-windows`, ADR-029. Export JSON v1 en instantané de lecture, manifeste SHA-256/compteurs, bibliothèque active, références de sources et provenance d’import. Restauration via aperçu/choix, identité conservée, références multiples, migration locale v4 et opérations nouvelles sur l’appareil courant ; aucun token ou ancienne séquence exporté/rejoué. Protection des suppressions et des éditions intervenues après l’aperçu. Le journal archivé ne relance pas les anciens imports.

Dix tests de sauvegarde SQLite passent, y compris reprise de 10 000 fiches et rollback du lot ; le test HTTP connecté à deux SQLite et les 30 tests serveur passent. Le nouveau test de prévisualisation sur téléphone a détecté un débordement : dialogue rendu défilable et pagination adaptable. Les résultats finaux et limites sont consignés dans docs/PRIVATE_BACKUP.md. IMP-007 reste IN_PROGRESS pour l’archive privée complète comprenant l’historique distant/futurs objets et la recette native de sélection de fichier ; le périmètre restaurable de bibliothèque est livré sans prétendre restaurer le serveur entier.

Validation finale de cette tranche : 46 tests Flutter et analyse réussis sous WSL et Windows natif ; contrat/fixture JSON vérifiés, 30 tests serveur et convergence HTTP de restauration réussis. APK debug final en 32,7 s ; build Windows final en 23,8 s, lancement et fermeture normale vérifiés. Aucun push, déploiement ou fichier privé versionné. Référence : docs/PRIVATE_BACKUP.md.

## Recherche locale normalisée — 21 octobre 2026

Branche `feat/recherche-normalisee`, basée sur `feat/sauvegarde-restauration`, ADR-030. Recherche principale insensible aux variantes d’accents latins, ligatures, typographie et pleine largeur ; titres, identités, suffixes et commandes non modifiés. Fonction SQLite déterministe exécutée dans l’isolate, pas de migration ni de dépendance supplémentaire. Une recherche vide garde son parcours simple ; les wildcards restent échappés après normalisation.

Quatre tests ajoutés passent, dont des homonymes distincts et des pages disjointes sur 10 000 fiches. Mesure WSL isolée sur 20 requêtes après préchauffage : p95 140,35 ms, maximum 153,43 ms ; RSS observé après mesure 152 256 512 octets. Les recherches restent un parcours local, sans promesse d’index catalogue ou de NFC/translittération Unicode complète. LOC-006 reste IN_PROGRESS pour titres alternatifs et recette native complète. Détails : docs/TITLE_SEARCH.md.

Validation finale : analyse et 50 tests Flutter passent sous WSL puis Windows natif ; 30 tests PostgreSQL et scénario réel HTTP de synchronisation/restauration passent. APK debug en 93,7 s, build Windows en 56,0 s. Premier contrôle de fenêtre non concluant à cinq secondes ; relance séparée concluante en 4 526 ms, fenêtre répondante et fermeture normale code 0. P95 Windows observé avec autres tâches concurrentes : 289,91 ms sur les mêmes 20 requêtes (pas un SLA ni une comparaison calibrée entre OS). Aucun push/déploiement ; recettes natives interactives, catalogue et compte de production restent à réaliser.

## Confirmation et récupération e-mail locales — 21 octobre 2026

Branche `feat/confirmation-recuperation-email`, basée explicitement sur `feat/recherche-normalisee`, ADR-031. L’utilisateur n’a pas encore de service d’envoi ni de domaine et les configurera plus tard ; accord pour avancer en local. Migration serveur 003, boîte de test protégée lisible uniquement par CLI en Development, quatre actions anonymes avec codes expirants à usage unique, quotas par adresse et révocation atomique des sessions. Écrans Flutter de confirmation/récupération, nouveau mot de passe répété, serveur/adresse liés à la demande et connexion manuelle après preuve. Aucun transport d’e-mail externe activé ou prétendu disponible.

Validation : 42 tests serveur PostgreSQL réels réussis (aucun ignoré), analyse et 55 tests Flutter réussis sous WSL puis Windows natif. CLI migration et démarrage Kestrel vérifiés. Deux tests Flutter HTTP réels passent : synchronisation/restauration entre deux SQLite, puis inscription avec preuve lue via CLI, confirmation, connexion, récupération et refus des anciens credentials/sessions. JSON du contrat et formatage Dart/C# vérifiés ; APK debug compilé en 153,9 s ; build Windows debug en 36,0 s, fenêtre répondante et fermeture normale code 0. Avertissements MSB8029 liés à la copie de build temporaire, sans erreur ATL.

SYN-002 reste IN_PROGRESS : transport de production, domaine, Google natif/réel et liaison des identités à finir. Aucun e-mail réel, fournisseur ou compte externe utilisé ; aucune CI distante ni publication. Le mode local est désactivé par défaut et explicitement refusé hors Development. Guide reproductible et limites de rétention/clés : docs/EMAIL_ACCOUNTS.md.

## Recette du téléphone Android — 21 octobre 2026

Branche `chore/recette-android`, basée sur `72b0c3a`. APK debug 1.0.0+1 installé et lancé sur Galaxy Note9 SM-N960F Android 10/API 29, puis parcours pilotés sur l’application réelle avec ADB/UI Automator. Inscription/confirmation via boîte locale, connexion, validation, ajout à 80 et correction hors ligne à 20 réussis. Arrêt forcé et relance : session native, projection et outbox conservées. Tunnel rétabli : 20 synchronisé. Une modification plus ancienne à 90 envoyée ensuite reste non retenue ; historique consulté, reprise manuelle explicite à 90 puis correction à 20 et +/− vérifiées.

Récupération native : mots de passe différents/code erroné refusés, code valide accepté, ancien mot de passe refusé et nouveau accepté. Ancien accès et ancien refresh du second client HTTP révoqués (401), bibliothèque préservée. Recherche et suppression confirmée synchronisée passent ; tombstone et absence de réapparition après redémarrage vérifiés. Déconnexion persistante, retour à la bibliothèque locale initiale, retrait du seul cache synthétique et du tunnel USB. Serveur/base jetables supprimés. Aucun correctif applicatif ni nouvelle compilation requis ; contrôle du journal du dernier processus sans exception fatale/non gérée.

SYN-010 passe à IN_PROGRESS : un téléphone réel et un pair HTTP synthétique sont vérifiés, pas encore deux applications natives simultanées. Imports/sauvegardes via sélecteurs Android, Google réel, autres versions Android et envoi externe restent hors de cette recette. Pas de nouveaux résultats unitaires ou de CI distante revendiqués. Preuves, empreinte de l’APK et procédure : docs/ANDROID_RECIPE.md.

## Recette Windows et Android natifs — 21 octobre 2026

Branche `chore/recette-windows-android` depuis `60cbafe`. Deux applications natives connectées au même compte synthétique sur Kestrel/PostgreSQL jetables : Android 80 → Windows 80 ; Windows 90 → Android 90 ; correction Android hors ligne à 20, arrêt/reprise puis reconnexion → Windows 20. Import CSV par sélecteur Android à 12 reçu également dans Windows. Sauvegarde JSON et export CSV réellement enregistrés par DocumentsUI ; JSON réouvert avec aperçu et protection des entrées existantes. Restauration explicitement cochée non validée dans cette recette.

Build Windows courant debug réussi en 143,3 s ; APK existant réutilisé. Pas de nouveaux résultats unitaires ni de CI distante revendiqués. SYN-010 reste IN_PROGRESS pour la matrice complète de concurrence/horloges, mais la limite historique « pas encore deux applications natives » est levée pour ces parcours. LOC-007, IMP-001/005/007 restent IN_PROGRESS pour leurs critères élargis. Preuves et limites : docs/ANDROID_RECIPE.md. Aucun déploiement ni fournisseur externe.

## Envoi d’e-mails configurable et Mailpit — 21 octobre 2026

Branche `feat/envoi-email-mailpit`, base explicite `48ee817`, ADR-032. `Identity__EmailEnabled` active/désactive émission et distribution ; modes `Disabled`, `LocalMailbox`, `Smtp` et premier adaptateur API `Resend`. Mailpit v1.27.8 épinglé dans un profil Compose optionnel lié à loopback, sans relais. Aucune clé réelle, aucun fournisseur ni VPS utilisé. File PostgreSQL protégée transactionnelle, reprises bornées après redémarrage, expiration et invalidation avant envoi, idempotence API ; SMTP au moins une fois avec Message-ID stable, doublon après perte d’accusé possible.

Codes six chiffres/dix minutes/cinq essais, SHA-256 protégé via Data Protection et clés serveur hors DB/dépôt. Délai d’une minute et cinq émissions/heure/adresse/action, vingt requêtes de preuve/inscription par dix minutes/IP/instance, réponses génériques. Le compteur d’essais survit aux erreurs HTTP et à la concurrence. Migration 004 additive : anciennes preuves invalidées, comptes/sessions/bibliothèques préservés ; clients et serveur à mettre à jour ensemble. Interface Flutter adaptée, zéro initial préservé, code non numérique refusé avant HTTP.

Validation serveur finale avec dépendance corrigée : build et 51 tests PostgreSQL réels réussis, aucun ignoré ; deux tests Flutter HTTP réels (sync/restauration, confirmation/récupération CLI) réussis ; Kestrel réel → distributeur → SMTP → Mailpit : confirmation, login, récupération, avis et révocation réussis. Smoke e-mail observé en 9,30 s, RSS API après scénario 119 412 kB (ni pic, charge ni budget total de production). Audit NuGet après épinglage explicite de System.Security.Cryptography.Pkcs 8.0.2 : aucun paquet vulnérable signalé dans les sources consultées. La borne transitive 8.0.1 initiale avait été signalée et remplacée avant livraison.

Analyse Flutter sans problème et 55 tests réussis sous WSL avec `--concurrency=1`. Premier passage simultané serveur/Flutter : timeouts ; passage séparé réussi. Une assertion de renouvellement a conduit à empêcher la réutilisation de chiffres d’une preuve encore non expirée du même compte/action. Une erreur de lecture du script pendant son édition a été corrigée par sa relance complète sans modification en cours ; le passage final complet est réussi. Syntaxe Bash/Python, JSON OpenAPI, Compose et 54 liens locaux des documents concernés contrôlés. Recettes et configuration : docs/EMAIL_ACCOUNTS.md.

SYN-002 reste IN_PROGRESS pour Google natif/réel, liaison d’identités, configuration des clés/domaine et délivrabilité fournisseur réelle. Pas de push, CI distante, e-mail externe ou déploiement ; authentification SMTP réelle et classification spam restent à valider ultérieurement. La recette native précédente reste décrite séparément, sans prétendre valider toutes les horloges/concurrences ni la restauration cochée par sélecteur Android.

Vérification Windows finale : analyse sans problème, 55 tests natifs réussis avec `--concurrency=1`, compilation debug réussie en 26,2 s ; fenêtre répondante après cinq secondes puis fermeture normale code 0. Avertissements MSB8029 du dossier temporaire, sans erreur ATL. Sources copiées sans caches WSL et champ de compte comparé aux sources finales.

APK Android final debug compilé en 69,8 s. Un essai complémentaire de restauration native cochée a été préparé avec un nouveau compte et une base synthétiques ; téléphone ensuite verrouillé/écran éteint, déverrouillage demandé à l’utilisateur. Aucun succès de ce dernier essai ni nouvelle installation APK revendiqué à ce stade.

## Restauration native Android choisie — 21 octobre 2026

Branche `docs/recette-restauration-android` depuis `7b6a95e`. Téléphone déverrouillé par l’utilisateur, APK final installé avec conservation des données. Recette sur compte/base synthétiques : JSON ouvert par DocumentsUI, restauration initiale à 80, édition à 20 conservée après redémarrage, réouverture du JSON puis case de remplacement réellement cochée (`checked=false` → `true`), confirmation à 80 et reprise à 80 après redémarrage. Instantané serveur : une seule entrée à 80, aucun doublon. Déconnexion et bibliothèque locale initiale vide vérifiées ; fichier/tunnel et ressources serveur jetables retirés. Preuves et empreinte APK : docs/ANDROID_RECIPE.md.

Le dernier blocage « téléphone verrouillé / restauration cochée non vérifiée / APK non réinstallé » est levé pour ce parcours. Aucun correctif applicatif, nouveau build ou résultat unitaire ajouté ; contrôle documentaire et `git diff --check` seulement en complément de la recette réelle. IMP-007 reste IN_PROGRESS pour l’archive complète (notamment historique distant et futurs objets), et SYN-010 pour la matrice élargie de concurrence/horloges. Aucun push, déploiement ou e-mail externe.

## Validation CI distante — préparation du 21 octobre 2026

Branche `chore/validation-ci-mvp` depuis `ef62a63`. Destination publique confirmée par l’utilisateur : `Hicha-m/manga-management`, initialement vide ; correction du remote local qui pointait vers un autre projet. Déclenchement manuel ajouté au workflow ; tests Flutter alignés sur `--concurrency=1`, déjà validé localement. Priorités actualisées dans AGENTS et ROADMAP : VPS/envoi d’e-mails externes après le MVP ; prochaine séquence CI → contrôles sync → catalogue/matching → premier tracker.

Contrôles de préparation : formatage des 26 fichiers Dart sans changement, structure YAML des trois jobs/événements/permissions/références épinglées et `git diff --check`. Pas de nouveau résultat de build/test applicatif revendiqué pour ces changements de configuration et documentation. BAS-004 reste IN_PROGRESS jusqu’aux preuves des jobs distants. Suivi : docs/CONTINUOUS_INTEGRATION.md.

## CI distante validée — 21 octobre 2026

BAS-004 passe à DONE : [run GitHub 39659596327](https://github.com/Hicha-m/manga-management/actions/runs/39659596327) du commit `bba67f3` terminé avec les trois jobs en succès, sans relance. Serveur : build/formatage, 51 tests PostgreSQL, migrations/readiness/auth et SMTP/Mailpit réels réussis. Android : formatage/analyse, 55 tests Flutter, 51 tests serveur, les deux parcours Flutter HTTP et SMTP/Mailpit réussis, APK debug compilé. Windows 2022 : analyse, 55 tests Flutter et exécutable debug compilé avec ATL. Journaux et statuts consultés ; liens des jobs dans docs/CONTINUOUS_INTEGRATION.md.

Branche publiée uniquement : `chore/validation-ci-mvp`, sur le dépôt public manga explicitement choisi. Aucun push d’une autre branche, fusion, CD ou déploiement. Le run valide un commit donné ; les publications documentaires suivantes déclenchent leur propre run, dont le résultat n’est pas présumé. Pas de nouvelle recette native sur ces runners. Suite prioritaire : SYN-010 et matrice de synchronisation, puis catalogue/matching et premier tracker vérifié. VPS et e-mails externes restent après le MVP.

## Suivi AniList et catalogue — 23 décembre 2026

Branche `feat/suivi-anilist`, ADR-033, voir docs/TRACKERS.md. Recentrage demandé par l’utilisateur sur sa lecture dans le navigateur : MAL-Sync écrit dans AniList, l’app lit AniList. Livré : lecture automatique d’une liste publique, fusion datée par champ, recherche MangaBaka, filtres par statut, tri par modification récente, application Linux.

EXT-004/005/006 restent IN_PROGRESS : lecture seule, réponses simulées dans les tests, essai réel avec le compte de l’utilisateur à faire. EXT-003 est sans objet tant que l’app n’écrit pas sur AniList. Builds Android et Windows de cette tranche non exécutés.
