# Stratégie de validation

## Objectif

Tester les garanties réelles : aucune perte de saisie locale, aucune mauvaise fusion silencieuse, correction descendante conservée, aucune fuite de notes privées, jobs récupérables et mémoire serveur compatible. Ne pas multiplier des tests qui recopient seulement l'implémentation.

## Niveaux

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

## Fixture reproductible

Manifest avec version, commit générateur, seed, nombre d'œuvres/lignes/titres, distribution des types/statuts, taille descriptions, taux de doublons/homonymes/erreurs et hashes des fichiers. Jeu minimal lisible et jeu 10 000 entrées ; corpus matching étiqueté séparé avec cas difficiles.

Les benchmarks enregistrent OS/CPU/RAM, versions, limites configurées, conditions chaud/froid, p50/p95/p99 et débit. Ne pas comparer deux versions sur des snapshots/hardware différents sans le signaler.

## Matrice métier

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

## Matrice sync et crash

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
| T-S14 | Remote sans mod_time en concurrence | Politique restant à spécifier ; ni fetch ni envoi/réception utilisés pour désigner le gagnant |

## Imports et matching

Parser UTF-8/BOM, titres accentués, quoted multiline, séparateur dans titre, decimals, champs vides, incohérence encodage. 10 000 lignes et crash au milieu : tous les états comptabilisés, pas de doublon d'effet.

Matching : homonymes, mêmes titres années/auteurs différents, suffixes suites, adaptation d'un roman, liens croisés invalides, description absente et normalizer version nouvelle. Mesurer precision auto-match et recall candidats ; tester correction/split conservant historique privé.

## Pipeline et worker

T-W01 : deux workers claim simultané → un lease/génération par job. T-W02 : expiration et reclaim → ancienne génération ne finalise pas. T-W03 : heartbeat sur vieux lease → refus. T-W04 : timeout de soumission après commit → reçu stable. T-W05 : hash entrée/sortie faux → rejet. T-W06 : modèle/handler incompatible → pas de job distribué. T-W07 : essais épuisés → dead-letter diagnostiqué.

T-P01 : RAW inchangé, config identique → pas de calcul redondant. T-P02 : RAW inchangé, nouvelle version cleaner → reprocessing possible. T-P03 : changement popularité seulement → description inchangée non retraitée. T-P04 : résultat V1 après sélection V2 → pas d'écrasement. T-P05 : deux essais non déterministes → outputs distincts traçables, publication unique. T-P06 : manifest/config/prompt absents → validation échouée si requis.

## Confidentialité et assistant futur

Toutes routes privées testées compte A vs B, ID deviné et permissions worker. Chunks/vecteurs privés filtrés avant retrieval. Note globale sans frontière, note au-delà progression, spoiler glissé dans description source, prompt injection dans RAW et contenu trop long.

LLM : citations vers vrais inputs, pas inventées ; abstention si contexte insuffisant ; tests de ranking et anti-spoiler indépendants du simple taux de réponse. Un test passé ne garantit pas qu'un modèle ne produira jamais un spoiler ; résultat et limite à présenter honnêtement.

## Performance et mémoire

Charge initiale proposée : bibliothèque 10 000 entrées, imports paginés, sync de deux appareils, scheduler léger et un worker externe ; nombre de comptes simultanés explicite dans le rapport. Mesurer p95 recherche, temps première page, pic client/server/DB, croissance WAL, taille RAW/index et queue age.

Dans l'enveloppe totale 1 Go, tester durée assez longue pour cache/WAL/rotation. Aucun modèle IA sur production. Si budget non tenu, réduire tailles/concurrence/processus, analyser allocation/requêtes puis réévaluer infra avec preuve.

## Migrations et restore

Ancienne SQLite avec outbox non vide → nouvelle version sans perte. Ancien client → API compatible ou erreur version lisible. Backup restauré sur DB distincte → contraintes, catalogue, notes, provenance et auth/key refs vérifiés. Ne pas faire un test destructeur sur production.

## Definition of done d'une release

Besoins de phase validés ; tests/analyses/build pertinents passés ; smoke tests OS faits ; documentation de lancement réelle ; budgets mesurés ; restore vérifié ; limitations connues consignées. Rapport court avec liens vers artefacts/versions plutôt qu'affirmation « tout fonctionne ».

## Cas d’import sans date à implémenter — ADR-023

- Premier import : progressions comparables 30/50 sans date → baseline 50 pour la nouvelle entrée.
- Entrée existante à 20, autre base à 80 sans date → 20 conservé tant que l’utilisateur ne choisit pas d’appliquer 80 ; aucun MAX.
- Choix explicite de 80 → nouvelle modification à la date du choix, date source toujours absente, provenance et historique conservés.

Scénarios attendus uniquement ; aucun test d’import exécuté à ce stade.

## Socle serveur d’identité — vérifications disponibles

`bash backend/tests/run-integration.sh` dans le dépôt parent lance PostgreSQL réel isolé, les tests HTTP/contrat, puis le processus Kestrel et la migration CLI. Les 20 tests couvrent les sessions, l’isolation A/B, la rotation concurrente et sa révocation, les expirations, lockout, nonce Google, absence d’auto-link, pagination, persistance sur nouveau host, payloads invalides et configuration de production. Les identités Google positives sont synthétiques et injectées uniquement dans le host de tests ; une vraie connexion fournisseur n’est pas annoncée testée. Aucun client Flutter, push/pull ou import n’est impliqué. Voir backend/README.md et TASKS pour commandes, preuves et limites.
