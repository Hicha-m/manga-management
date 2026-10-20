# Modèle métier et invariants

## Objets fondamentaux

`Work` : identité canonique d'une œuvre. `SourceWork` : identité chez un fournisseur. `LibraryEntry` : relation privée entre un utilisateur et une œuvre, ou une entrée provisoire en attente de rapprochement. `ReadingProgress` : position personnelle, distincte d'une sortie disponible. `MetadataObservation` : information proposée par une source. `SelectedMetadata` : valeur actuellement affichée et raison de sélection.

Le nombre d'œuvres du catalogue n'est ni le nombre de lignes CSV, ni la taille de toutes les bibliothèques additionnées.

## R1 — Un type unique

`work.type ∈ {MANGA, MANHWA, MANHUA, OTHER}` et non nul. Les fournisseurs peuvent utiliser d'autres typologies ; leur valeur originale est archivée et un mapping versionné propose le type interne. Pays d'origine et langue initiale sont des indices, pas une preuve absolue. Traduction française d'un manhwa → toujours manhwa si identité connue.

Les tags/genres sont multiples et ne remplacent pas le type. Roman source, adaptation BD, anime et suite sont des identités distinctes reliables par `work_relation`. Les animes sont confirmés comme fonctionnalité future hors MVP (ADR-024), à concevoir après le MVP. Les autres médias ne sont pas ajoutés automatiquement.

## R2 — Initialisation MAX, puis dernière modification

La première intégration agrège les progressions comparables connues dans un groupe d'initialisation. `MAX(30,50,42)=50`. Après finalisation, toute modification normale suit l'ordre des modifications, y compris `80 → 20`.

Le groupe n'est pas rouvert par chaque resynchronisation ou par ajout d'un nouveau connecteur. Si un tracker nouvellement connecté possède un état incompatible sans horodatage crédible, présenter une décision, ne pas utiliser MAX silencieusement. Les chapitres de traductions ou éditions incompatibles ne sont pas comparés sans mapping.

La révision logique serveur ordonne les commits et le change feed ; la date de modification désigne la valeur gagnante, jamais la date d’envoi/réception (ADR-020). L’ordre du feed ne dépend donc pas de l’horloge Windows/Android ; il ne prouve pas la vraie chronologie de deux modifications offline concurrentes ; voir `SYNC.md`.

## R3 — Provenance et transformations

Une donnée brute externe utile est conservée séparément de ses transformations. Toute transformation importante expose ses entrées, sa version, sa configuration et les paramètres nécessaires à son explication/reproduction. RAW ne change pas après insertion ; nettoyage et correction produisent de nouveaux résultats.

Cela ne signifie pas archiver éternellement des tokens ou des données privées non nécessaires. Les obligations de suppression/rétention et les conditions des sources encadrent la conservation. Les secrets sont exclus avant constitution du RAW catalogue.

## R4 — Séparation catalogue/personnel

Metadata refresh n'altère pas progression, notes ni rangs. Les notes privées ne sont pas proposées comme description publique. Les transformations privées conservent leur `user_id`. Aucun matching ne change le propriétaire d'une entrée.

## R5 — Identité avant fusion

Un ID externe est unique à l'intérieur de son fournisseur. Un titre n'est pas une clé primaire et peut être homonyme. Une correspondance proposée, confirmée et rejetée sont des décisions différentes. Une fusion d'œuvres nécessite une preuve et une possibilité de correction. Deux entrées d'un même utilisateur fusionnées exigent une décision de progression et de notes, pas une suppression arbitraire.

## R6 — Écriture idempotente

Une opération utilisateur porte un UUID stable. Le même ID avec le même payload retourne le résultat initial ; le même ID avec un autre payload retourne une erreur. Une reconnexion ne double pas les effets.

Un résultat de traitement possède une identité de calcul et une publication unique. Plusieurs essais LLM peuvent produire des sorties différentes ; chaque essai reste distinct et une seule sortie est publiée pour un job donné. Dédupliquer ≠ démontrer le déterminisme.

## R7 — Évaluation facultative et contextuelle

Une bibliothèque peut avoir 10 000 entrées dont seulement quelques centaines classées. L'absence d'évaluation est inconnue, jamais « mauvais ». Les tiers appartiennent à une liste d'un utilisateur ; ordre des catégories puis ordre des items. Le label `S`, `Incroyable` ou `Peak` n'a pas de valeur mathématique intrinsèque.

Le rang n'est comparable qu'au sein de la même liste et de sa version. Un tier 1 d'un Top Combats ne signifie pas automatiquement meilleure œuvre globale. Un changement de nom ne change pas le classement ; un déplacement oui.

## R8 — Notes libres

Note globale modifiable sans plage de chapitres obligatoire. Notes spécifiques sur position/plage facultatives. Périmètre de spoilers distinct de la position de lecture enregistrée lors de la rédaction : l'utilisateur peut savoir des éléments au-delà de sa progression.

Rédiger, ne rien rédiger ou relire sont tous des usages valides. Aucune fonction ne force un récap par chapitre ou transforme ces notes en commentaires sociaux.

## R9 — Actualisation sans blocage

Afficher les données présentes ; une demande prioritaire déclenche un job dédupliqué. L'ancien contenu reste accessible. `last_checked_at` désigne une vérification réussie ; `last_changed_at` un changement constaté ; ils ne sont pas interchangeables.

## R10 — Worker remplaçable

PC, VPS, VM, conteneur : même rôle logique de calcul. La queue et l'autorité de publication restent serveur. Un worker disparu ne bloque pas définitivement un job ; lease et fencing déterminent qui peut rendre un résultat.

## Numérotation proposée

Progression numérique en décimal exact, API en chaîne comme `"73"` ou `"73.5"`. Le cas « spécial », « prologue » ou édition incompatible nécessite `chapter_label` et `numbering_scope`. Une donnée externe inconnue n'est pas transformée en zéro. `NULL` = pas de position connue ; `"0"` = position zéro explicite.

Un `chapter_end` doit être ≥ `chapter_start` dans la même numérotation. Les chapitres maximaux disponibles doivent être contextualisés par langue/édition/source. « 18 chapitres de retard » n'est affiché que si la différence est réellement comparable ; les labels spéciaux ne se soustraient pas.

## Statuts proposés

Publication : `UNKNOWN`, `ONGOING`, `COMPLETED`, `HIATUS`, `CANCELLED`. Lecture : `PLANNED`, `READING`, `PAUSED`, `COMPLETED`, `DROPPED`. Les transitions sont des choix utilisateur, sans automates restrictifs inutiles. Les suppressions utilisent des tombstones pour la sync.

Jobs : `PENDING`, `LEASED`, `RUNNING`, `SUCCEEDED`, `FAILED`, `DEAD_LETTER`, `CANCELLED`. Matching : `PENDING`, `AUTO_MATCHED`, `NEEDS_REVIEW`, `MANUAL_MATCHED`, `REJECTED`, `UNMATCHED`. Ces états ne sont pas interchangeables avec l'état d'une entrée de bibliothèque.

## Exemples de comportement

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

## Extension anime confirmée — ADR-024 — après le MVP

Fonctionnalité différée : les indications suivantes concernent uniquement une évolution après le MVP. Aucun ajout de type, unité, migration ou contrat anime n’est requis pour livrer le MVP manga.

Type ANIME proposé comme valeur de l’enum interne étendue. Une adaptation anime et son manga restent des œuvres distinctes, avec leurs propres IDs, entrées, statuts et progressions. Chapitres pour la lecture, épisodes pour le visionnage, volumes séparés : aucun MAX inter-unités ni conversion arbitraire. Les règles de date de modification, d’initialisation unique, d’ajout manuel et d’historique s’appliquent également aux animes. Les contrats devront porter explicitement l’unité. Saison, film, OVA/ONA et épisodes spéciaux : conserver l’identité et le format fournis ; leur modélisation détaillée reste à préciser avant migration. Le schéma SQLite v1 reste limité aux types et chapitres actuellement implémentés.
