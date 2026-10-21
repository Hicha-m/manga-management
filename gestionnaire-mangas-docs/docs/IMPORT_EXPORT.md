# Import, export et migration des données personnelles

État du 21 octobre 2026 : le périmètre ci-dessous reste la cible complète. Le [guide des imports livrés](CLIENT_IMPORTS.md) distingue les fonctions implémentées des limites : aperçu/mapping, lots reprenables et CSV réversible existent ; catalogue canonique, résolution AniList et archive serveur complète restent à développer. La [sauvegarde privée v1](PRIVATE_BACKUP.md) restaure maintenant la bibliothèque active et ses références.

## Besoin

Un CSV peut ne contenir que titre et chapitre. Aucune description n'est exigée pour créer une entrée personnelle. Importer 10 000 lignes doit se faire sans immobiliser l'application ni perdre les lignes qui restent ambiguës.

## Format cible

```csv
title;chapter;reading_status;source;external_id;work_id;chapter_label;numbering_scope
Solo Leveling;73;READING;;;;;default
Titre alternatif;12.5;PAUSED;;;;;default
Œuvre inconnue;;PLANNED;;;;Prologue;edition-a
```

`title` requis en l'absence d'ID résolvable ; `chapter` facultatif et décimal exact non négatif. Les autres champs sont facultatifs. Le fichier minimal `title;chapter` est accepté. `work_id` ne fait autorité que s'il est validé dans ce serveur/catalogue, pas s'il vient d'une instance inconnue.

## Détection et mapping

UTF-8 préféré ; BOM UTF-8 accepté. Proposer séparateur `;`, `,` ou tabulation selon parsing, puis afficher preview. CSV avec quotes, séparateur dans titre et retours ligne dans un champ correctement gérés par un parser CSV, jamais split ligne par ligne naïf.

Mapping de colonnes configurable (`titre`, `name`, `manga`, `chapitre`, `progress`, etc.) et conservé par import. Encodage incertain : afficher aperçu et demander mapping/encodage plutôt que remplacer silencieusement tous les accents par `�`.

Une virgule décimale n'est convertie que dans une colonne numérique et après résolution du séparateur. Ne pas traiter `12,5` comme deux champs valides. Les noms de sources sont mappés à leurs clés enregistrées.

## Validation par ligne

États : `PARSED`, `VALIDATED`, `INVALID`, `MATCH_PENDING`, `NEEDS_REVIEW`, `APPLIED`, `SKIPPED`, `FAILED_RETRYABLE`. Chaque ligne porte son numéro et son payload original privé.

Erreurs précises : titre/ID absent, progression invalide, statut inconnu, ID mal formé, source non supportée, numérotation incompatible, ligne trop longue, colonnes inattendues. Une erreur n'arrête pas toutes les autres lignes si le format global reste parseable.

Ne pas traduire un champ vide en zéro. Les champs supplémentaires peuvent être conservés dans le payload d'import privé ou explicitement ignorés avec avertissement de preview, pas injectés dans le catalogue partagé.

## Pipeline

1. Calcul hash du fichier et attribution import_id.
2. Parsing borné/streaming ; stockage des lignes originales.
3. Normalisation versionnée, validation et preview.
4. Choix de mode et confirmation de l'utilisateur.
5. Création/association d'entrées personnelles et jobs de matching.
6. Rapprochement progressif via IDs, titres alternatifs et autres critères disponibles.
7. Initialisation MAX uniquement pour les nouvelles entrées du groupe comparable.
8. Résolution des cas ambigus, export du bilan.

L'import n'a pas besoin de télécharger toutes les couvertures. Une entrée provisoire immédiatement consultable évite d'attendre le matching massif.

## Modes proposés

| Mode | Nouvelles entrées | Entrées existantes |
| --- | --- | --- |
| `ADD_ONLY` | Ajout/initialisation | Pas de modification, ligne signalée |
| `INITIAL_LOAD` | Baseline groupée et MAX comparable | Ne réinitialise pas une entrée déjà active |
| `UPDATE_EXISTING` | Ajout permis selon réglage | Mise à jour avec ordre/provenance ; preview de conflit |

`INITIAL_LOAD` concerne la première intégration réelle, pas un bouton permettant de réappliquer MAX après chaque correction. Pour un CSV sans timestamp importé après création de la bibliothèque, les changements sont un choix d'import courant explicitement confirmé, pas des modifications historiquement « nouvelles » présumées.

## Doublons

Même ligne dans un import : tracer occurrence et skip/agrégation, pas effacer sa présence du bilan. Même external_id valide : même candidat, sauf contradiction de preuve à revoir. Même titre normalisé : candidats possibles, jamais preuve de doublon à lui seul.

Plusieurs lignes correspondant à la même nouvelle entrée dans le même groupe initial : MAX si progression comparable, sinon revue. Deux titres homonymes restent deux entrées provisoires tant que le rapprochement n'est pas prouvé.

## Idempotence et reprise

Clé de ligne `(import_id, row_number)` ; mutations associées à des operation_id stables dérivées ou enregistrées. Les checkpoints n'avancent qu'après commit du batch. Chaque phase se reprend sur les états persistés.

Le hash du fichier aide à proposer la reprise d'un import déjà réalisé ; il n'interdit pas un réimport volontaire avec un nouveau mapping/mode. Calcul key inclut version parser/normalizer/config. Batch initial proposé : 100–500 lignes suivant taille, sans promesse de performance avant mesure.

## Annulation

Annuler arrête les futurs batches/jobs de cet import. Les lignes déjà appliquées restent et leur nombre est affiché. Un undo complet éventuel doit respecter modifications utilisateur postérieures et références ajoutées ; ne pas faire un DELETE global sur le fichier comme si rien d'autre n'avait changé.

## Bilan exact

Compteurs de phase et nombre de lignes uniques : total = appliquées + ignorées + invalides + en attente/revue + erreurs, avec partitions documentées pour éviter de compter la même ligne deux fois. Afficher pour chaque erreur motif et action possible. Conserver les 10 000 lignes à la fin, y compris celles sans œuvre canonique.

## Export CSV

Inclure titre affiché, titres/IDs utiles, progression exacte, label/scope, statut de lecture, date et version format. UTF-8 et quotes correctes. La sortie « tableur » doit neutraliser le risque d'interprétation comme formule des cellules commençant par `=`, `+`, `-` ou `@` sans corrompre le titre original ; convention d'échappement réversible documentée. Un export de données machine peut garder les valeurs exactes avec avertissement approprié au format, ou utiliser JSON.

## Export complet structuré

Archive personnelle proposée : `manifest.json`, `library.jsonl`, `notes.jsonl`, `lists.jsonl`, `history.jsonl` suivant disponibilité. Manifest : schema_version, exported_at, compte/pseudonyme, compteurs, fichiers et SHA-256. Ne pas exporter tokens, mots de passe, secrets worker ni données d'autres comptes.

Un export personnel n'est pas une sauvegarde complète du catalogue/serveur. Il suffit à restaurer les données privées en recréant les bindings utiles, avec rapport des IDs canoniques inconnus.

## Tests essentiels

BOM, accents, CSV quoté multiline, séparateur dans titre, chapitre fractionnaire/vide, encodage douteux, doublons homonymes, arrêt après batch committé, reprise fichier identique, nouveau mapping, 10 000 lignes et export/réimport. Tester aussi fichier malveillant trop grand et champs excessifs sans charger tout en mémoire.

## Décision du 20 octobre 2026 — Bases sans date

ADR-023 confirme deux parcours : première intégration des nouvelles entrées avec MAX comparable ; import ultérieur sans date de modification avec conservation des valeurs existantes et choix manuel des valeurs à appliquer après aperçu des différences. L’application confirmée crée une nouvelle modification datée au moment du choix, traçable à l’import ; la date source reste absente. Aucun MAX ni écrasement automatique sur une entrée déjà initialisée.

Les formats réels seront fournis par l’utilisateur : examiner extension, structure, noms et types des champs, identifiants, conventions de progression et présence/sémantique des dates avant de définir le mapping. Le CSV ci-dessus reste le format cible proposé, pas une contrainte sur les fichiers à fournir. Les exemples de tests à versionner seront synthétiques et anonymisés ; ne pas committer une bibliothèque privée fournie. Les parsers locaux initiaux sont décrits dans CLIENT_IMPORTS ; ils n’infèrent aucune date historique.

## Échantillons reçus

Les sept formats fournis ont été examinés en lecture seule ; structures, volumes, mappings candidats et limites des dates sont consignés dans [IMPORT_FORMATS.md](IMPORT_FORMATS.md). Les importeurs locaux disponibles et leurs limites figurent dans CLIENT_IMPORTS.

## Extension anime confirmée — après le MVP

Fonctionnalité différée : les indications suivantes concernent uniquement une évolution après le MVP. Aucun ajout de type, unité, migration ou contrat anime n’est requis pour livrer le MVP manga.

L’export MAL `myanimelist/anime` entre dans le périmètre (ADR-024). Mapper `series_animedb_id` dans l’espace MAL anime, distinct de MAL manga ; `my_watched_episodes` est la progression personnelle, `series_episodes` le total catalogue. Le format `series_type` (TV, film, OVA, etc.) reste une métadonnée source, distincte du statut de visionnage. Prévoir type/unité dans le format d’échange versionné et préserver le CSV minimal manga existant ; contrat exact à définir avant implémentation.
