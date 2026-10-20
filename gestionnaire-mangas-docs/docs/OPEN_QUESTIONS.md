# Questions ouvertes et choix de travail

Ne pas transformer les propositions ci-dessous en décisions validées. Les questions bloquantes concernent le premier code du sous-système, pas la rédaction des documents indépendants.

| ID | Sujet | Proposition de travail | Quand trancher |
| --- | --- | --- | --- |
| Q01 | Flutter Windows/Android | Flutter/Dart confirmé le 20 octobre 2026 ; version à épingler | Choix du framework clos ; version avant initialisation |
| Q02 | API | ASP.NET Core/C# confirmé le 20 octobre 2026 ; version à épingler | Choix du framework clos ; version avant initialisation |
| Q03 | DB serveur et accès SQL | PostgreSQL confirmé ; Npgsql 9.0.5 et SQL paramétré retenus pour le socle serveur, ADR-025 | Avant migrations |
| Q04 | SQLite client / état UI | SQLite confirmé ; prototype sqlite3 3.7.1 et StatefulWidget, voir ADR-019 | Avant persistance client |
| Q05 | Authentification | E-mail + mot de passe et Google confirmés le 20 octobre 2026 (ADR-021) ; récupération et liaison des identités à définir | Avant sync distante |
| Q06 | Chapitres fractionnaires/spéciaux | Prototype : millièmes entiers exacts et incrément 1 ; labels/scopes multiples différés, ADR-019 | Avant schéma progression |
| Q07 | Premier tracker | Choisir selon API/auth/droits et bibliothèque réelle ; pas selon popularité supposée | Avant premier connecteur |
| Q08 | Direction par tracker | Import et sync ; écriture seulement pour adaptateurs vérifiés et activés | Avant mise en service |
| Q09 | Dernière modification concurrente | Date de modification gagnante confirmée, jamais envoi/réception ; historique borné. Import sans date : existant conservé, application manuelle (ADR-023). Dates égales/incohérentes à traiter (ADR-020) | Avant moteur de sync |
| Q10 | Fin d'initialisation/MAX | Confirmé le 20 octobre 2026 : MAX une seule fois par entrée à l’initialisation ; sources suivantes selon date de modification ; ajout et corrections manuels autorisés. Clôture technique du groupe à spécifier | Avant fusion d'import |
| Q11 | Statuts de lecture | Prototype : Planned/Reading/Paused/Completed/Dropped ; ADR-019 | Revoir au mapping tracker |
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

## Informations manquantes

Aucun dépôt GitHub cible, code existant, domaine, fournisseur d'hébergement, credentials, fichier CSV réel ou contrat fournisseur complet n'a été fourni pour cette livraison. La documentation ne prétend donc pas connaître leurs chemins, versions ou limites.

Les règles R1/R2 retrouvées viennent de l'historique ; R3 et le worker proviennent de la discussion fournie. L'ancien terme « temps strictement croissant » ne spécifie pas un algorithme d'horloge ; la proposition est explicite dans `SYNC.md`.

## Procédure de décision

Pour chaque choix : objectif, options pertinentes, prototype si nécessaire, résultat et ADR. Enregistrer qui a décidé et la date. Aucun choix de projet voisin ne sert de validation implicite. Les décisions réversibles de détails peuvent être prises pendant la tâche ; ne pas interrompre le travail pour une valeur de pagination ajustable.
