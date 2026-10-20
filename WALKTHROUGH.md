# Walkthrough du projet — de la décision à la livraison

Projet : gestionnaire de bibliothèque de mangas, manhwa, manhua et autres œuvres.

Date : 20 octobre 2026. Version du guide : 1.0.

## 1. Ce que ce guide permet de reconstruire

Ce walkthrough est le mode d'emploi du travail. Il décrit comment choisir une tâche, réfléchir à sa solution, conserver les décisions et leurs sources, expérimenter, développer, tester, livrer puis reprendre le projet après une pause.

À partir du dépôt et des preuves liées, une autre personne doit pouvoir répondre :

- Quel problème voulait-on résoudre ?
- Quelle demande ou observation en est à l'origine ?
- Quelles hypothèses et options ont été examinées ?
- Pourquoi cette solution a-t-elle été retenue ?
- Quelles limites ou incertitudes restent présentes ?
- Quelle version du code l'implémente ?
- Quelles vérifications ont réellement été exécutées ?
- Comment reproduire le résultat et revenir à un état connu ?
- Quelle est la prochaine action concrète ?

La traçabilité visée est : besoin → ticket → décision ou expérience → modification du code → tests → revue → livraison → observation en usage.

Ce document complète les 26 fichiers existants. Il ne constitue pas un audit du dépôt, ne prétend pas que des tests applicatifs ont déjà été exécutés et ne valide pas une stack encore proposée. Les modèles et exemples ci-dessous deviennent des preuves uniquement lorsqu'ils ont été remplis à partir du travail réel.

## 2. La règle de documentation

Chaque décision doit laisser une trace durable avant ou avec son intégration. La profondeur de cette trace dépend de sa portée.

| Décision ou activité | Trace de référence | Contenu nécessaire |
| --- | --- | --- |
| Besoin confirmé ou modifié | REQUIREMENTS et ticket lié | Origine, comportement, critères, remplacement éventuel |
| Choix structurant | ADR dans DECISIONS, ou fichier ADR indexé | Contexte, options, raisons, preuves, conséquences |
| Choix local à une fonctionnalité | Ticket et PR | Choix, raison, impact, test associé |
| Hypothèse non vérifiée | Journal/ticket avec statut HYPOTHÈSE | Risque, moyen de vérification, prochaine action |
| Essai technique | Rapport d'expérience | Protocole, environnement, entrées, résultats, conclusion |
| Erreur ou piste abandonnée | Ticket/expérience/journal | Symptôme, tentative, résultat, raison de l'abandon |
| Travail de séance | Journal daté | Objectif, faits, décisions liées, tests, point de reprise |
| Mise en production | Release et note d'exploitation | Version, contrôles, migrations, retour et limites |

Une décision locale est donc documentée elle aussi ; elle utilise une trace courte, liée au changement. Les choix qui touchent plusieurs fonctions, les données, la sécurité, les dépendances, la performance ou la compatibilité méritent une ADR dédiée.

Conserver une justification synthétique, vérifiable et utile : éléments examinés, options, critères et conclusion. Les captures brutes ou conversations complètes peuvent servir de contexte complémentaire ; la décision doit rester lisible sans devoir les relire entièrement.

## 3. Statuts : distinguer ce que l'on sait de ce que l'on suppose

Utiliser explicitement ces statuts dans les notes et décisions :

| Statut | Signification |
| --- | --- |
| BESOIN CONFIRMÉ | Comportement demandé ou validé par le propriétaire du produit |
| PROPOSITION | Option envisagée, pas encore actée |
| HYPOTHÈSE | Affirmation à vérifier |
| MESURÉ | Résultat obtenu avec protocole et environnement indiqués |
| DÉCIDÉ | Choix acté, avec date et responsable de décision |
| IMPLÉMENTÉ | Code intégré ; la vérification est référencée séparément |
| VÉRIFIÉ | Contrôles exécutés, preuves et limites indiquées |
| SUPERSÉDÉ | Remplacé par un choix identifié ; historique conservé |
| INCONNU | Information manquante ou non déterminable actuellement |

Exemple : « SQLite conserve les éditions après redémarrage » est un objectif de fonctionnement tant que le parcours de crash/redémarrage n'a pas été testé sur une version donnée. « Flutter + ASP.NET Core » reste une proposition tant que la décision correspondante n'est pas actée.

## 4. Organiser les références sans multiplier les autorités

Le dépôt Git est l'endroit durable où conserver code, décisions, documentation et petits jeux de test. GitHub peut héberger les tickets, PR, résultats CI et releases si ce dépôt est effectivement utilisé. Un rapport critique doit garder un résumé durable dans le dépôt : les logs CI peuvent expirer.

| Information | Référence faisant autorité |
| --- | --- |
| Besoins et règles actuels | REQUIREMENTS / DOMAIN |
| Architecture actuelle | ARCHITECTURE / DATABASE / contrats |
| Motifs et évolution des choix | DECISIONS et ADR |
| Travail à faire/en cours | Issues et tableau s'ils sont adoptés ; sinon TASKS |
| Grandes étapes | ROADMAP |
| État de reprise | CURRENT_STATE proposé |
| Faits d'une séance | Journal daté |
| Résultats de tests/expériences | Rapports associés à une version |
| Fonctionnalités réellement livrées | Releases et CHANGELOG |

À l'adoption d'un tableau GitHub, TASKS devient un résumé lié aux tickets. Conserver un seul backlog détaillé. Documenter le passage de l'un à l'autre.

Arborescence complémentaire proposée, à créer progressivement lorsque le contenu existe :

```text
WALKTHROUGH.md
docs/
  CURRENT_STATE.md
  DECISIONS.md
  journal/
    AAAA-MM-JJ-session-01.md
  sprints/
    S01.md
  adr/                         # Seulement si le registre devient trop long
    ADR-NNN-titre.md
  experiments/
    EXP-NNN-titre.md
  evidence/
    TEST-NNN-synthese.md
```

Les noms ci-dessus sont une convention à intégrer. Ils ne désignent pas des fichiers déjà livrés par ce walkthrough. Les gros rapports, modèles ou datasets restent dans un stockage adapté ; le dépôt conserve manifest, hash, localisation récupérable et politique de conservation.

## 5. Première séance : établir le point de départ

Objectif : partir du projet réel, puis rapprocher cet état de la documentation.

1. Identifier le dépôt, la branche et le commit examinés.
2. Lire les instructions AGENTS et les commandes README.
3. Identifier les technologies, versions épinglées et environnements.
4. Essayer installation, démarrage, build et tests existants.
5. Classer les résultats : réussi, échoué, non exécuté, bloqué.
6. Comparer le code aux besoins et ADR ; noter les divergences.
7. Choisir le prochain résultat utilisateur assez petit pour être démontré.
8. Écrire CURRENT_STATE et le journal de séance avec les commandes réellement exécutées.

Livrable : un état de référence. Une erreur préexistante est enregistrée comme telle avec sa reproduction ; elle n'est pas masquée ni attribuée à une fonctionnalité future.

Aucun contrôle impossible sur l'environnement disponible n'est déclaré réussi. Un test Windows reste à exécuter sur Windows si la séance a eu lieu uniquement sur Linux.

## 6. Préparer le sprint

Cadence de travail proposée dans l'échange précédent : deux semaines, à ajuster selon disponibilité et expérience. Il s'agit d'une organisation agile adaptée au projet, pas d'une affirmation de conformité complète à Scrum.

Au début :

1. Estimer le temps réellement disponible et réserver une marge pour problèmes/revue.
2. Formuler un objectif utilisateur unique et démontrable.
3. Sélectionner les tickets compatibles avec cet objectif et leurs dépendances.
4. Identifier le principal risque technique ; programmer une expérience courte si nécessaire.
5. Établir tests et preuve de démonstration.
6. Répartir les petites tâches et limiter le travail simultané.

Une seule fonctionnalité en développement actif par personne est une bonne limite initiale. Finir et vérifier un incrément avant d'en ouvrir plusieurs autres. Les urgences et changements de périmètre sont tracés avec leur effet sur l'objectif.

Modèle de sprint :

```text
Sprint : SNN
Dates et capacité réelle :
Objectif utilisateur :
Critère de démonstration :
Tickets sélectionnés :
Dépendances et décisions ouvertes :
Risque principal et expérience prévue :
Tests indispensables :
Changements de périmètre, date et raison :
Résultat démontré :
Travail restant :
Amélioration choisie pour le sprint suivant :
```

## 7. Déroulement exact d'une séance de travail

### Avant de modifier le code

Lire CURRENT_STATE, ticket choisi, ADR pertinentes et contrats touchés. Vérifier branche, diff en cours et santé des contrôles utiles. Écrire dans le journal l'objectif de séance et le prochain résultat attendu.

Définir l'exemple qui montrera que le changement fonctionne. Rechercher les comportements existants et réutiliser leurs composants avant de proposer une nouvelle dépendance.

### Pendant la séance

Conserver les questions, hypothèses, expériences et décisions au fur et à mesure, sous forme concise. Rattacher les décisions locales au ticket ; ouvrir une ADR si leur portée dépasse cette tâche. Garder les erreurs significatives et pistes rejetées avec leur cause observée.

Développer par petits changements testables. Après chaque changement important, exécuter les contrôles adaptés. Une panne surprenante devient un cas reproductible avant d'être corrigée lorsque cela est possible.

### Avant de s'arrêter

Enregistrer le code et les notes dans un état identifiable. Indiquer si la branche est stable ou en cours, les tests passés/échoués/non exécutés, le blocage éventuel et la toute prochaine action. Mettre CURRENT_STATE à jour.

La phrase de reprise doit être exécutable mentalement : « ajouter le test d'arrêt entre commit SQLite et envoi réseau », plutôt que « continuer la sync ».

## 8. Modèle de journal de séance

```text
Session : AAAA-MM-JJ-session-NN
Objectif :
Ticket(s) et besoin(s) :
Branche / commit de départ :
Environnement utile :

Observations de départ :
Questions et inconnues :
Hypothèses à vérifier :
Options examinées et raisons :
Décisions locales / ADR liées :
Expériences et résultats liés :
Modifications effectuées :

Contrôles :
- Commande exacte :
- Version du code et jeu de données :
- Résultat / preuve :
- Limite ou contrôle non exécuté :

Échecs et tentatives écartées :
État final / commit ou PR :
Blocage éventuel et action pour le lever :
Prochaine action précise :
```

Une séance peut se conclure par une hypothèse réfutée et aucun code intégré. Elle reste utile si elle a produit une conclusion et évité une mauvaise décision.

## 9. Préparer une fonctionnalité avant son développement

Ticket minimal :

```text
ID et titre :
Besoin lié : REQ-...
Comme utilisateur, je veux ... afin de ...

Contexte et origine de la demande :
Comportement attendu :
Périmètre de cette livraison :
Critères d'acceptation observables :
Cas limites et erreurs importantes :
Décisions/contrats concernés :
Risques et inconnues :
Plan de tests :
Preuve attendue :
Dépendances et prochaine action :
```

Une tâche est prête quand son résultat et son contrôle sont compréhensibles. Une inconnue structurante conduit à une expérience bornée, pas à une implémentation fondée sur une certitude supposée.

## 10. Documenter une décision

### Décision locale

Exemple de forme, pas choix déjà accepté : « le ticket utilise une opération SET_PROGRESS portant une valeur absolue. Motif : le retry d'un incrément pourrait compter deux fois le même changement. Vérification : test de réponse perdue après commit. Compatibilité : schéma d'opération versionné. »

Même une courte trace contient le pourquoi et la vérification. La PR pointe vers cette trace ; elle n'oblige pas à recopier le même texte dans quatre fichiers.

### ADR structurante

```text
ID : prendre le prochain numéro libre dans DECISIONS
Titre :
Date / auteur de proposition :
Statut : PROPOSÉ / DÉCIDÉ / SUPERSÉDÉ
Responsable et date de décision :

Besoin et contraintes concernés :
Problème précis :
Faits / sources :
Hypothèses et inconnues :
Critères de comparaison :
Options réellement examinées :
Expérience éventuelle et résultats :
Choix et justification :
Conséquences positives et coûts :
Limites connues :
Migration / retour possible :
Condition et date de réexamen :
Tickets, tests, PR et commits associés :
ADR remplacée / remplaçante :
```

Une proposition de l'assistant conserve son auteur et son statut ; elle ne devient pas une validation utilisateur par répétition. Si une décision change, créer son remplacement et corriger les descriptions actuelles tout en gardant l'ancienne justification dans l'historique.

## 11. Conserver les sources

Pour une source externe : titre, auteur/éditeur, URL officielle, date de consultation, version ou commit si disponible, point précis utilisé et limite d'interprétation. Distinguer extrait de source, observation locale et conclusion.

Pour une demande utilisateur : date, formulation utile, reformulation métier et validation connue. Pour une conversation : noter le besoin ou la décision dans le dépôt avec suffisamment de contexte pour survivre à l'inaccessibilité du chat. Un lien de conversation seul est insuffisant pour reprendre le travail.

Pour une expérience : conserver code/config/entrées et preuve récupérables. Un hash seul permet vérifier un fichier retrouvé ; il ne recrée pas un fichier perdu. Un lien CI peut expirer : archiver la synthèse et, si nécessaire, l'artefact important sans secrets.

Les références API se revérifient avant leur activation ; une documentation ancienne n'établit pas les capacités actuelles du fournisseur. Enregistrer schéma/fixtures autorisées et date du contrôle.

## 12. Expérimenter avant un choix risqué

Exemples : mesure mémoire du serveur, performance recherche 10 000 œuvres, packaging Windows, comportement de concurrence PostgreSQL, capacité d'horodatage d'un tracker.

Modèle :

```text
EXP-NNN — Question précise
Décision que l'expérience doit éclairer :
Hypothèse :
Critère de succès défini avant l'essai :
Durée maximale de l'investigation :
Commit / code exécuté :
Machine, OS, runtime, versions et limites :
Données, nombre d'éléments, version et hashes :
Configuration, seed si utilisé, horloge contrôlée si utile :
Commandes et étapes :
Résultats bruts ou emplacement durable :
Synthèse des mesures :
Comparaison au critère :
Biais / limites / erreurs :
Conclusion : retenu, rejeté, inconclusif
Décision ou expérience suivante :
```

Déclarer « inconclusif » est acceptable. Une mesure sur PC 16 Go ne prouve pas qu'un serveur complet tient dans 1 Go. Un test avec un utilisateur ne démontre pas une capacité multi-utilisateur importante.

## 13. Tests : le cycle de développement

Pour les règles critiques : définir résultat attendu → écrire un test qui échoue pour la bonne raison → implémenter → vérifier le passage → améliorer le code en conservant le comportement.

Pour un bug : reproduction → résultat attendu → test de régression → correction → contrôle de non-régression.

Associer les contrôles à leurs risques :

| Risque | Contrôle utile |
| --- | --- |
| Mauvaise règle MAX/dernière modification | Tests métier avec chronologie explicite |
| Saisie perdue après fermeture | SQLite réel, arrêt/reprise à points définis |
| Double effet après retry | Réponse réseau perdue après commit serveur |
| Événement de sync omis | Transactions concurrentes et lecture de curseur |
| Mauvais matching | Corpus étiqueté avec homonymes et suites |
| Ancien worker publie trop tard | Lease expiré, nouveau claim, résultat ancien |
| Fuite entre comptes | Tests d'autorisation compte A/B et scopes worker |
| Import lourd bloquant | Dataset versionné 10 000 lignes et UI observée |
| Mise à jour qui détruit les données | Migration d'ancienne base contenant outbox |
| Sauvegarde inutilisable | Restauration sur environnement isolé |

Ne pas fixer un nombre arbitraire de tests comme preuve de fiabilité. La couverture de code aide à trouver des zones non exercées ; le comportement couvert et la pertinence des assertions sont examinés séparément.

Utiliser de vraies bases pour leurs propriétés transactionnelles. Les fournisseurs réels ont des contrôles séparés et limités ; les tests fréquents utilisent fixtures et simulateurs contrôlés.

## 14. Rapporter un résultat de test

Chaque résultat important indique commit, environnement, versions, commande, dataset et date. Pour une mesure, préciser chaud/froid, répétitions, unités, latences pertinentes et mémoire totale observée.

```text
TEST-NNN — Titre
Besoin / risque / ticket :
Commit testé et modifications locales éventuelles :
Environnement :
Données et configuration :
Commande/procédure exacte :
Résultat attendu :
Résultat observé :
Statut : PASSÉ / ÉCHOUÉ / NON EXÉCUTÉ / BLOQUÉ
Preuve ou rapport :
Limite :
Anomalie et prochaine action :
```

Un test ne lançant pas le code modifié, un test ignoré ou une vérification manuelle non effectuée n'est pas « passé ». Les échecs préexistants restent visibles. Un résultat produit par l'assistant doit être relié à son exécution réelle, pas seulement annoncé dans un message.

Conserver une durée de rétention appropriée aux rapports ; les preuves de releases importantes doivent rester récupérables au-delà de la durée courte des logs ordinaires.

## 15. Exemple complet : progression hors ligne

Exemple pédagogique, à transformer en ticket réel après audit du dépôt.

Besoin : REQ-002 et REQ-020. Objectif : modifier de 73 à 74 sans réseau et retrouver 74 après fermeture complète.

1. Écrire les critères : valeur valide, durabilité locale, opération pending, affichage après redémarrage, erreur visible si sauvegarde échoue.
2. Identifier les points de décision : transaction de projection/outbox, identité d'opération et valeur absolue.
3. Consulter les ADR existantes ; conserver une décision locale si elle applique simplement un choix déjà acté.
4. Préparer une petite base locale reproductible contenant l'entrée au chapitre 73.
5. Ajouter les tests de validation, commit atomique et reprise.
6. Implémenter le minimum UI → cas d'usage → repository → transaction SQLite.
7. Vérifier les tests et le parcours sur la plateforme disponible.
8. Examiner les points de crash : avant commit, après commit, avant accusé réseau.
9. Lier ticket, diff/PR et rapport de tests ; documenter les plateformes non encore vérifiées.
10. Intégrer quand les critères de cette tranche sont satisfaits, puis démontrer.

La synchronisation distante peut constituer une histoire suivante. L'incrément local doit préserver les informations nécessaires sans prétendre que le parcours multi-appareils est déjà livré.

Chaîne de références illustrative : REQ-002 → ticket à créer → décision locale/ADR pertinente → PR/commit réel → TEST-NNN → version livrée. Les valeurs réelles remplacent les placeholders ; aucun ID ou commit fictif n'est conservé comme preuve.

## 16. Revue, intégration et preuve de livraison

La PR indique problème, comportement final, critères, décisions liées, tests réellement exécutés, migrations et limites. Le diff doit permettre une revue ciblée. La personne/outil auteur et le validateur éventuel sont indiqués sans inventer une revue indépendante.

CI : format/analyse, build et tests pertinents ; contrôles obligatoires bloquants avant merge. Les scénarios sensibles peuvent demander une exécution plateforme ou intégration supplémentaire. Les décisions et la documentation modifiées sont intégrées avec le code correspondant.

Définition de terminé pour une histoire : critères satisfaits, tests pertinents passés, revue effectuée selon moyens disponibles, preuves liées, état réel documenté, aucune perte de données non maîtrisée et limites explicites.

Définition de livrable : version identifiable, artefact récupérable, installation/mise à jour documentées, migrations contrôlées, sauvegarde/restauration pertinentes, smoke test et plan de retour. Merge, build, publication d'un paquet et déploiement sont des événements distincts à dater.

## 17. Faire évoluer la capacité avec des preuves

L'objectif de scalabilité est formulé en dimensions mesurables : œuvres par bibliothèque, comptes actifs simultanés, taille des imports, jobs/minute, latence, RAM totale, disque et coût. La contrainte connue de 10 000 œuvres ne définit pas à elle seule le nombre d'utilisateurs supportés.

Pour chaque choix ayant un impact de capacité, conserver : charge cible, limites actuelles, protocole de mesure, résultat observé, marge, goulot identifié et condition de réexamen.

Exemple : « la queue PostgreSQL reste la proposition initiale pour limiter les processus. Son réexamen sera déclenché par un dépassement mesuré des objectifs de délai/contention fixés pour les jobs, après analyse des index et batches ». Le seuil doit être choisi puis mesuré ; un nombre arbitraire de jobs ne suffit pas.

Ordre de travail : mesurer → identifier le goulot → comparer corrections simples/options → expérimenter → décider → migrer de façon réversible → mesurer à nouveau. Une modification d'architecture pour la capacité garde une ADR et un plan de migration.

Les paramètres opérationnels comme taille de batch/concurrence peuvent être ajustés selon limites et métriques ; leurs versions sont enregistrées dans les expériences/runs. Si un changement modifie le résultat sémantique d'un traitement, il exige une nouvelle configuration d'identité de calcul.

## 18. Point de reprise et prévention de l'abandon

CURRENT_STATE répond en quelques minutes à : où en est le projet, qu'est-ce qui fonctionne réellement, quel risque reste, quelle prochaine action entreprendre ?

```text
Mis à jour le :
Objectif produit actuel :
Dernière version utilisable / commit :
Branche de travail et travail non intégré :
Comment lancer et tester : référence README + commande utile
Dernier résultat de tests et date :
Fonctions réellement démontrées :
Ticket actif :
Blocage et action pour le lever :
Décisions proposées à trancher :
Trois prochaines actions maximum :
Prochaine action réalisable en 15–30 minutes :
Risque ou dette à ne pas oublier :
```

Fin de séance : ce point de reprise est obligatoire dans l'organisation proposée. Début de reprise après pause : lire cet état, vérifier branche/versions, exécuter les contrôles utiles et corriger les écarts avant d'ajouter une nouvelle fonctionnalité.

Maintenir une version utilisable et un objectif limité. Les idées futures vont au backlog avec leur raison et priorité. Lors d'une pause longue, enregistrer une note de suspension avec état, dépendances et premier pas de reprise. Une activité non terminée conserve sa trace et peut être replanifiée sans reconstruire tout le contexte.

## 19. Contrat de travail avec l'assistant

À chaque reprise de travail sur le code, l'assistant lit AGENTS, CURRENT_STATE, ticket actif et documents pertinents. Il indique ce qu'il compte vérifier, réalise un incrément autorisé, exécute les contrôles disponibles et conserve les preuves.

Ses nouvelles idées restent propositions jusqu'à décision selon leur portée. Il ne change pas silencieusement stack, règle de sync, schéma, droits de données ou périmètre produit. Les choix locaux autorisés sont documentés avec leur raison dans ticket/PR.

La fin d'intervention indique : résultat, décisions prises/proposées, fichiers/versions concernés, contrôles effectués, limitations et prochaine action. Les informations nécessaires à la continuité sont écrites dans le dépôt ; elles ne restent pas uniquement dans la conversation.

Le rôle du propriétaire du produit : définir priorités et usages, valider les arbitrages structurants, réaliser les recettes matérielles nécessaires et signaler les incompréhensions. L'aide IA ne remplace pas une preuve d'exécution ou une revue indépendante lorsqu'elle est nécessaire.

## 20. Incidents et apprentissage

Un bug significatif crée une entrée avec comportement attendu/observé, version, reproduction, cause confirmée ou inconnue, correction, test de régression et conséquence sur les données.

Incident de production : priorité au confinement et à la préservation des données ; conserver ensuite chronologie, impact, récupération et mesures préventives. Distinguer cause prouvée et hypothèse. Les échecs documentés servent aux décisions futures et évitent de répéter une piste déjà invalidée.

Chaque fin de sprint produit une revue du résultat et une amélioration de méthode : tests trop lents, tâches trop grandes, documentation inaccessible, dépendance instable, manque de recette Android, etc. Choisir une action vérifiable plutôt qu'une résolution vague comme « mieux s'organiser ».

## 21. Traçabilité minimale à vérifier avant fermeture

| Contrôle | Question |
| --- | --- |
| Origine | Le besoin et sa source sont-ils identifiables ? |
| Compréhension | Le comportement attendu est-il explicite ? |
| Décision | Les choix et raisons sont-ils écrits au bon endroit ? |
| Incertitude | Hypothèses et contrôles non exécutés sont-ils visibles ? |
| Implémentation | Le commit/PR correspondant est-il identifiable ? |
| Validation | Les tests ont-ils été réellement exécutés sur cette version ? |
| Reproduction | Commandes, données et environnement sont-ils récupérables ? |
| Données | Migration, sync, confidentialité et reprise sont-elles couvertes si touchées ? |
| Livraison | La version et ses limites sont-elles annoncées fidèlement ? |
| Continuité | La prochaine action est-elle écrite ? |

Ces contrôles documentent les faits applicables. Un item sans objet est marqué avec sa raison, plutôt que coché comme s'il avait été testé.

## 22. Première application de ce walkthrough

Le prochain travail concret consiste à créer un ticket d'état des lieux du dépôt et à produire le premier CURRENT_STATE depuis l'exécution réelle. À partir de cet état, sélectionner la première tranche locale et ses tests.

Ordre proposé pour cette première séance :

1. Retrouver le dépôt réel et lire ses instructions.
2. Faire l'inventaire des composants présents.
3. Exécuter les commandes d'installation/build/tests disponibles et enregistrer les résultats.
4. Comparer stack et règles effectivement codées aux décisions documentées.
5. Inscrire les décisions ouvertes, sans réinitialiser le travail existant.
6. Écrire le point de reprise et le ticket de première fonctionnalité.

Ce walkthrough n'implique aucune création de ticket, branche ou commit dans un dépôt externe qui n'a pas été fourni pour cette intervention. Il livre la procédure et ses modèles prêts à intégrer.

## 23. Références du guide

Documents du projet relus dans la conversation : ROADMAP, TASKS, TESTING et DECISIONS du dossier documentaire initial. Ce guide utilise leur distinction besoins confirmés/propositions, leurs invariants et leurs tests critiques ; il ajoute la procédure de travail et de continuité.

Demandes du 20 octobre 2026 : démarche professionnelle agile, tests essentiels, décisions documentées avec sources, capacité d'évolution et prévention de l'abandon. Ces demandes sont l'origine du présent walkthrough.

Références générales consultées dans l'échange précédent : [Scrum Guide](https://scrumguides.org/scrum-guide.html) pour backlog/incréments/inspection et [The Practical Test Pyramid](https://martinfowler.com/articles/practical-test-pyramid.html) pour articulation des niveaux de tests. Les conventions de journaux, IDs, classement des preuves et point de reprise sont des propositions adaptées à ce projet, pas des exigences attribuées à ces sources.
