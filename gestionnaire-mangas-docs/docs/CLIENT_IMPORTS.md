# Imports et export CSV livrés — 21 octobre 2026

Depuis la bibliothèque, ouvrir **Importer / exporter**. Choisir un ou plusieurs fichiers, vérifier le type/statut par défaut et les lignes proposées, puis confirmer. Aucun fichier privé fourni n’est automatiquement chargé dans un compte. Les animes restent hors MVP.

## Formats et choix

- TXT `titre;chapitre` sans en-tête : première ligne conservée. CSV UTF-8/BOM, séparateurs détectés, champs quotés et multilignes. En-tête et colonnes titre/chapitre réglables. Un changement de mapping crée une nouvelle prévisualisation ; refaire les sélections voulues.
- CSV Comick : `type` porte le statut, pas le type d’œuvre. Les URLs MAL/AniList/MangaUpdates connues donnent des identifiants de source ; aucun appel fournisseur.
- XML MAL manga : progression personnelle `my_read_chapters`, jamais le total catalogue. XML anime et DTD refusés.
- JSON Comick dans un TXT : codes numériques à mapper explicitement. `read_at` ne devient pas une date de modification.
- GDPR AniList : seules les lignes de listes utiles sont extraites ; profil, e-mail, IP et activité exclus. Titres et type de média manquent : lignes conservées pour revue, aucun faux titre ni import automatique. Résolution distante à développer.

Limites : 20 Mio pour la sélection et 20 000 lignes ; lecture des fichiers bornée, parsing dans un isolate, aperçu de 50 lignes. UTF-8 invalide refusé. Volumes, scores et champs privés extraits restent dans le journal d’import ; ils ne deviennent pas des chapitres ou des champs de catalogue.

## Identité et application

Les références explicites permettent de retrouver une entrée privée ; un UUID déterministe interne est distinct de l’identifiant fournisseur et ne crée aucune œuvre canonique. Des références pointant vers plusieurs fiches entraînent une revue. Aucun rapprochement automatique par titre : deux homonymes restent distincts. Sans références communes, **Associer** permet de choisir une fiche existante. Les correspondances Comick interne/HID ou les identités absentes demandent encore cette association ou un futur catalogue.

Dans une même sélection, les lignes d’une nouvelle entrée ayant le même identifiant et un type compatible donnent le MAX initial. Chaque ligne normalisée source reste immuable ; la progression retenue est stockée séparément. L’initialisation se ferme à la confirmation. Un nouveau fichier n’ouvre jamais un nouveau MAX sur une entrée existante.

Les entrées existantes sont décochées par défaut. L’aperçu présente les chapitres existant/importé. Cocher choisit la progression et, s’il existe dans la source, le statut ; titre/type locaux sont conservés. Un chapitre absent conserve l’existant. La confirmation est une nouvelle modification datée, jamais une prétendue date historique de source. Une fiche changée depuis l’aperçu n’est pas écrasée : revue nécessaire.

## Durabilité et provenance

Migration SQLite v2 → v3 additive et transactionnelle : imports, lignes et associations de références ; projections/outbox existantes préservées. Lots de 100 : projection, outbox, séquence et marqueur appliqué dans une transaction. Une erreur SQL annule le lot entier. Une opération stable par job/ligne empêche les doublons de reprise. Le bouton d’arrêt conserve les lots validés ; la reprise garde la date de confirmation originale, y compris après redémarrage. Les dix imports récents sont consultables. Les compteurs partitionnent toutes les lignes, y compris regroupées, conservées et à revoir.

Hash du fichier, numéro source, format, version 1 du parser, valeurs nécessaires et paramètres normalisés sont conservés dans la base privée. Un mapping corrigé crée un nouvel import. Les octets complets du fichier ne sont pas archivés : conserver le fichier original pour retraitement exact. Le journal d’import et les associations locales ne sont pas synchronisés/exportés ; seules les entrées et leurs modifications suivent la sync. La rétention des journaux reste à définir ; le plafond de 1 000 concerne l’historique serveur, pas les imports ou les opérations en attente.

La migration n’a pas de downgrade automatique. Revenir à une ancienne application après écriture exige une sauvegarde préalable ; ne pas effacer les tables ni l’outbox pour contourner une version refusée.

## Export

CSV privé version 1 : ID d’entrée, titre, type, statut, progression exacte. UTF-8/BOM, séparateur point-virgule, quotes et CRLF. Les titres commençant par `=`, `+`, `-` ou `@` sont préfixés d’une apostrophe avec marqueur `formula_escaped=1` ; seul ce format versionné retire l’échappement au réimport. Aucun token exporté. La sauvegarde passe par le sélecteur natif Windows/Android, y compris les URI Android.

L’export porte sur les entrées actives, jusqu’à 20 000 ; ce n’est pas une sauvegarde complète des notes, imports, historique ou catalogue. Il n’est pas un instantané transactionnel pendant des éditions concurrentes. La [sauvegarde structurée v1](PRIVATE_BACKUP.md) et sa restauration sont désormais disponibles au périmètre bibliothèque active et provenance d’import. Historique distant, purge et bilan exportable restent à faire.

## Vérifications

35 tests Flutter réussis sous Linux, analyse sans problème ; tests SQLite réels avec rollback outbox, reprise de 205 lignes, réimport, MAX initial, baisse choisie, aperçu périmé, homonymes, migration et roundtrip CSV. Test de mise en page sur fenêtre de téléphone ; sélecteurs natifs non exercés par ce test.

Test HTTP réel avec deux SQLite, Kestrel et PostgreSQL : import sur le premier client puis import explicitement choisi à 20 sur le second ; convergence à 20. Les 30 tests serveur passent aussi. Ce n’est pas une recette sur deux appareils physiques.

Fixture synthétique déterministe de 10 000 lignes : 100 lots, aucune ligne perdue, aperçus de 50. Dernière mesure sous WSL avec compilation Android concurrente : 12 116 ms, fichier SQLite 21 848 064 octets, RSS du processus de test observé après traitement 227 966 976 octets (ni pic mémoire ni budget serveur). Les premiers essais, avant enrichissement de provenance, étaient proches de 7 s. Pas de p95, SLA ou mesure téléphone déduit de cet essai.

Inspection en lecture seule des échantillons via `dart run tool/check_import_samples.dart ../../.file` : TXT 2, CSV Comick 915, XML manga 716 chacun ; JSON Comick 916 à mapper, GDPR AniList 901 à résoudre, XML anime refusé. Aucun contenu privé versionné, aucun appel fournisseur ou import dans une bibliothèque réelle.

Compilation APK debug avec le sélecteur natif réussie (172,1 s au premier passage). Vérification Windows complémentaire après installation d’ATL : analyse et les mêmes 35 tests réussis, compilation debug en 86,2 s et lancement/fermeture normale vérifiés. Sélection/sauvegarde natives et import via l’interface sur appareil physique restent non vérifiés ; le test synthétique d’import a bien été exécuté sur Windows.
