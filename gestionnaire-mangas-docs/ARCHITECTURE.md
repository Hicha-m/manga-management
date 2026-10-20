# Architecture technique

## Statut et principes

Les contraintes produit et la stack Flutter + SQLite + ASP.NET Core + PostgreSQL sont confirmées par l’utilisateur (20 octobre 2026, ADR-002). Le premier serveur utilise Npgsql 9.0.5 et SQL paramétré explicite (ADR-025) ; le client SQLite est décrit dans ADR-019. Les contrats de synchronisation restent partiels et leur moteur n’est pas encore livré. Le choix du worker reste ouvert (Q15).

Architecture à trois responsabilités : présentation locale, application/métier via API, stockage. Le worker est un exécuteur des jobs de la couche application, pas une quatrième autorité métier. Le client possède une copie locale utile ; le serveur est l'autorité de convergence inter-appareils et des données partagées.

## Composants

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

## Organisation cible

Le backend est un monolithe modulaire avec modules `Identity`, `Catalog`, `Library`, `Synchronization`, `Imports`, `Matching`, `Processing` et, plus tard, `Preferences` et `Assistant`. Quelques projets .NET suffisent ; un module ne nécessite pas un processus séparé.

La couche Domain porte les invariants sans dépendre HTTP. Application orchestre des transactions et des interfaces de persistance. Infrastructure implémente ces interfaces ; Api traduit requêtes/réponses. La séparation des repositories peut rester légère : pas de repository générique qui cache des requêtes inefficaces, pas de CQRS complet imposé.

Le client est organisé par fonctions : `library`, `work_detail`, `search`, `import`, `sync_status`, `settings`, puis `notes` et `lists`. Un repository local fournit les listes paginées et observables. Une modification met à jour l'état affiché après commit SQLite. Les traitements d'import et indexation locale s'exécutent sans bloquer le thread UI.

## Flux de progression

1. L'utilisateur passe de 73 à 74.
2. Transaction SQLite : nouvelle projection et opération durable avec `operation_id`, `device_id`, `device_seq`, `base_revision` et version du payload.
3. L'UI affiche 74 et l'état « à synchroniser ».
4. Sync envoie l'opération ; l'API déduplique et applique R2.
5. PostgreSQL enregistre état, résultat d'opération et événement de change feed dans la même transaction.
6. Le client conserve l'accusé serveur puis récupère les changements ; les autres appareils reçoivent 74.

Une coupure entre 4 et 6 conduit à renvoyer la même opération, pas à ajouter un deuxième chapitre. Le contrat de progression utilise une valeur absolue, pas un simple `increment` côté serveur.

## Flux d'import

Fichier → validation locale/serveur → preview → confirmation → lignes persistées → candidats → matching → entrées de bibliothèque. L'entrée personnelle peut exister sans matching final : l'utilisateur continue à lire. Les lignes ambiguës alimentent une liste de résolution ; aucun scan externe séquentiel ne bloque tout le fichier.

Les connecteurs enrichissent progressivement le catalogue. Un premier import regroupe les valeurs connues pour appliquer MAX une seule fois. La frontière d'initialisation et les imports ultérieurs sont décrits dans `docs/SYNC.md`.

## Flux catalogue

Observation externe → RAW versionné → extraction et hashes de champs → transformations → candidat de métadonnée → validation/sélection → projection `work`. Un nouveau RAW ne signifie pas forcément qu'il faut recalculer toutes les descriptions ou changer la projection.

La sélection conserve sa règle et ses entrées. Si un résultat ancien arrive alors qu'une source plus récente existe, il devient consultable dans l'historique mais ne remplace pas automatiquement la sélection actuelle.

## Flux worker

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

## Production et budget

Le budget total 1 Go inclut OS, API, PostgreSQL, proxy et ordonnanceur. La file reste dans PostgreSQL au départ. Redis, broker, Elasticsearch et service vectoriel séparé ne sont pas des dépendances initiales. L'ordonnanceur fait uniquement des requêtes paginées et de l'I/O bornée.

Une configuration limitée ne suffit pas à garantir ce budget ; valider une charge réaliste dans l'enveloppe cible avant mise en production. Les modèles IA ne sont jamais chargés sur le serveur 1 Go. Un conteneur ou une VM n'ajoute pas de puissance à la machine hôte.

## Cohérence et transactions

- Projection utilisateur + événement + résultat idempotent : une transaction.
- Claim de job : verrou de ligne et mise à jour conditionnelle, sans calcul sous verrou.
- Publication de résultat + état terminal du job : une transaction.
- Merge d'œuvres : opération auditable avec redirections et mapping des associations ; pas de suppression aveugle.
- Change feed : séquence par utilisateur sérialisée jusqu'au commit, afin qu'un curseur ne saute pas un événement committé tardivement.

Une séquence SQL attribuée avant commit ne constitue pas à elle seule un curseur fiable de lecture concurrente. Le protocole complet est dans `docs/SYNC.md`.

## Versions et compatibilité

Version d'API dans `/v1`, version de payload des opérations et schémas de jobs indépendantes. Le serveur doit annoncer sa plage de compatibilité client/worker. Déploiement compatible avec la version précédente pendant une fenêtre documentée ; migration SQLite non destructive et sauvegarde locale avant changement risqué.

## Disponibilité et limites

Sans worker, la consultation et la progression fonctionnent ; les jobs lourds attendent. Sans fournisseur, la bibliothèque locale et les métadonnées connues restent accessibles. Sans API, les clients travaillent hors ligne et gardent l'outbox. Sans réseau, aucune promesse de recherche dans le catalogue distant ni d'actualisation immédiate des sources.

« Actualiser maintenant » signifie prioriser une demande dès que réseau, quotas et workers nécessaires le permettent. La donnée existante reste visible. La production ne dépend pas de la présence permanente du PC personnel.
