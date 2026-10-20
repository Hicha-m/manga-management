# Synchronisation offline-first et trackers

## Objectif

Conserver une expérience locale immédiate, rendre les changements durables et converger entre appareils sans doubler les effets ni confondre intégration initiale et modification ordinaire. Dernière modification gagnante et historique borné confirmés le 20 octobre 2026 ; modalités temporelles et de rétention proposées dans ADR-020, à vérifier avant implémentation.

## Identifiants et horloges

Chaque installation reçoit `device_id`. Chaque modification reçoit UUID `operation_id` et `device_seq` strictement croissant localement, persistés avec la transaction. Le serveur maintient une `revision` strictement croissante par utilisateur pour l'ordre committé du change feed. Chaque entité a sa dernière révision.

Conserver `client_modified_at`, `received_at`, `source_modified_at` quand disponible et `base_revision`. Ces champs ne sont pas synonymes. Horloge physique décalée, timestamp de récupération et vraie date de modification distante doivent être distingués.

Une horloge logique/HLC peut être ajoutée si un prototype démontre son intérêt ; elle n'est pas une preuve de chronologie réelle entre appareils déconnectés. La règle utilisateur « dernière mise à jour » nécessite une politique explicite quand l'ordre réel est inconnaissable.

## Politique R2 — décision utilisateur et modalités proposées

1. Avant finalisation initiale : MAX des progressions comparables du groupe d'initialisation.
2. Après finalisation, changement causal : une opération construite sur la révision courante remplace le champ concerné, même en baisse.
3. Plusieurs opérations d'un même appareil : respecter `device_seq`, retransmettre les manquantes avant les suivantes pour la même entité. Les opérations distinctes restent absolues.
4. Base ancienne avec champ inchangé depuis cette base : fusion de champs disjoints possible.
5. Même champ modifié concurremment : la dernière modification l’emporte automatiquement, même en baisse. Pas de choix manuel obligatoire pour départager les progressions concurrentes. Les valeurs écartées et le motif sont conservés dans l’historique borné.
6. Précision utilisateur : comparer la date de dernière modification (client_modified_at ou source_modified_at), jamais la date d’envoi, de réception ou de récupération. Une modification ancienne envoyée tardivement ne remplace pas une modification datée plus récemment. Un retry conserve l’identité et la date de modification originales.

La réception serveur ordonne les commits et le change feed ; elle ne désigne pas la valeur gagnante. La proposition précédente de recours à cet ordre pour départager les valeurs est retirée. Imports sans date : voir ADR-023 (existant conservé, application manuelle). Dates égales ou incohérentes et autres cas temporels ambigus : politique à définir, sans substitution par l’ordre d’envoi/réception ni retour automatique à MAX. Conserver les observations utiles ; ne pas présenter ces cas comme résolus. L’identification des dates non fiables et la cohérence entre date, causalité et séquence appareil restent à spécifier et tester. Aucune garantie de chronologie réelle entre appareils hors ligne à horloges fausses.

## Historique personnel borné

Besoin confirmé : conserver les modifications pour consulter les valeurs précédentes après arbitrage automatique. Proposition initiale : 1 000 opérations par compte, toutes entrées confondues, limite configurable ; ce périmètre et ce nombre restent ajustables après mesure. Une opération portant sur plusieurs champs compte une fois. Conserver les champs modifiés et leurs valeurs avant/après, la valeur candidate écartée, l’appareil/source, les dates originales, la révision serveur et le motif d’arbitrage. Pas de covers ni de métadonnées catalogue complètes dans chaque événement.

Historique paginé et filtrable par entrée. Reprendre une ancienne valeur crée une nouvelle modification ; cela ne réécrit pas l’histoire. État courant, décision et historique sont atomiques ; purge des plus anciennes lignes par lots. La limite concerne l’historique consultable, jamais les opérations locales non acquittées, les reçus d’idempotence, le change feed ou les tombstones : ces données ont leurs propres garanties de rétention. Le plafond porte sur les lignes ; tailles de payload, index, WAL et sauvegardes doivent aussi être bornés ou mesurés. Aucun benchmark de stockage n’est encore livré.

## Initialisation

Décision utilisateur du 20 octobre 2026 (ADR-022) : MAX une seule fois par entrée ; une source ajoutée ensuite suit la date de modification, sans nouvelle agrégation MAX sur les entrées existantes. Les nouvelles entrées ont leur propre initialisation. Ajout manuel et corrections manuelles restent possibles hors ligne, y compris à la baisse. Chaque correction est une nouvelle modification datée soumise à la même règle, pas une priorité permanente sur les sources externes ; elle est conservée dans l’historique borné.

Une entrée créée manuellement peut être initialisée immédiatement avec sa valeur saisie. Un import initial/connexion initiale crée un groupe explicite qui rassemble les observations comparables avant finalisation. Les entrées sont consultables pendant le matching.

Après finalisation, `initialized_at` ne revient pas à NULL sur chaque sync. Un nouvel import propose un mode explicite : ajouter uniquement, intégration initiale des nouvelles entrées, ou mise à jour des entrées existantes. Pour une ancienne entrée sans timestamp externe fiable, preview et résolution évitent d'écraser une correction volontaire.

Si l'utilisateur modifie une entrée pendant son initialisation, enregistrer l'opération séparément ; après agrégation du baseline, rejouer sa modification comme une modification ultérieure. Ne pas la remplacer avec un MAX arrivé tardivement.

## Écriture locale

Transaction SQLite :

- Validation métier.
- Lecture de la projection/base serveur.
- Attribution séquence appareil et UUID.
- Écriture de la projection optimiste.
- Insertion d'une opération immutable dans l'outbox.
- Commit puis notification UI.

Une erreur de disque ne produit pas un succès visuel mensonger. L'outbox conserve payload, version, hash, essais et prochain retry. L'utilisateur peut consulter les changements en attente.

## Push

Client envoie un batch borné à `POST /v1/sync/push`. Le serveur authentifie propriétaire/appareil, contrôle schéma, déduplique l'ID et son hash puis applique chaque opération dans l'ordre requis. Accusé par opération : `APPLIED`, `DUPLICATE`, `CONFLICT`, `REJECTED` ou `RETRY_LATER`.

Une réponse partielle ne permet de supprimer que les opérations définitivement acquittées. Un timeout conserve tout ce dont l'accusé est inconnu. Même `operation_id` renvoyé ; ne pas créer un nouvel UUID à chaque retry.

Un conflit acquitté peut sortir de la file de transport mais doit rester durable dans la table de conflits et ses variantes. `RETRY_LATER` conserve l'opération dans l'outbox. Une opération rejetée requiert correction ou action visible, pas une boucle infinie.

## Pull et curseur

`GET /v1/sync/pull?cursor=...&limit=...` retourne uniquement les changements du compte authentifié, tombstones incluses. Le curseur est opaque et lié au propriétaire/schema. Le client applique page + checkpoint dans une transaction.

Garantie nécessaire : aucun événement committé tardivement avec révision inférieure au checkpoint déjà donné. Proposition simple : verrou `user_sync_state` tenu jusqu'au commit de la mutation, attribution d'une révision contiguë à chaque événement, état + événement atomiques. Les mutations d'un même utilisateur sont donc sérialisées brièvement.

Ne pas utiliser un `BIGSERIAL` global attribué avant commit comme unique garantie : deux transactions pourraient committer dans l'ordre inverse. Aucun calcul lourd ou appel HTTP n'a lieu sous ce verrou.

## Bootstrap d'un appareil

Créer un snapshot cohérent à révision R, retourner un manifest/token et des pages reproductibles à cette révision, puis pull des événements > R. La pagination ne doit pas mélanger un inventaire ancien et des pages fraîches.

Proposition MVP : snapshot durable de références et projections privées bornées, produit par batch et expiration. 10 000 entrées n'impliquent pas une transaction HTTP longue sur toutes les métadonnées. Évaluer mémoire et coût disque. Alternative à acter : MVCC serveur avec session bornée ; éviter les transactions longues ouvertes pendant les interruptions du mobile.

## Outbox et projection serveur

Au pull, mettre à jour la projection serveur de base et rejouer les opérations locales non acquittées pour l'affichage. Les notes/rangs concurrents n'utilisent pas une réécriture aveugle de l'objet complet. Un conflit doit afficher ce qui diffère et préserver la saisie locale.

## Suppressions

Une suppression crée un tombstone versionné ; ne pas retirer immédiatement toute preuve d'existence. Un appareil offline avec base ancienne ne recrée pas silencieusement l'entrée supprimée. Une restauration est une opération explicite plus récente.

Après expiration de rétention du feed/tombstones, retourner `CURSOR_EXPIRED` et imposer bootstrap. Avant ce bootstrap, conserver l'outbox ; confronter les opérations locales au nouvel état, sans ressusciter automatiquement des objets absents.

## Trackers

Un adaptateur déclare `catalog_read`, `list_read`, `progress_write`, `status_write`, `remote_modified_at`, `remote_revision`, conventions de pagination et numérotation. L'application ne prétend pas que MangaDex, AniList et MangaUpdates offrent les mêmes possibilités.

Cycle entrant : récupérer page → préserver observation utile → comparer au dernier état distant observé → ignorer si inchangé → vérifier binding/numérotation → intégrer baseline initial ou opération ordinaire → enregistrer résultat et checkpoint distant.

Cycle sortant : sélectionner état personnel approuvé → vérifier capacité/scope/binding → appeler tracker → enregistrer état exporté et token d'origine → confirmer par réponse ou prochaine lecture. En cas de timeout d'écriture distante, vérifier l'état avant retry lorsque le fournisseur n'offre pas de clé idempotente.

## Anti-boucle

Conserver `last_seen_remote_hash`, `last_exported_hash`, `last_exported_operation_id` et révision distante si disponible. Un état identique à la dernière exportation est un écho, pas une nouvelle modification utilisateur. La date de fetch ne rend jamais une valeur « plus récente ».

Une source sans date/révision de modification ne permet pas de garantir last-modified-wins entre tracker et client offline. Dans ce cas, conserver la baseline observée et les valeurs existantes ; pour un import, proposer l’application manuelle selon ADR-023. Ne pas utiliser la date de récupération, d’envoi ou de réception pour désigner le gagnant. Ne pas promettre une propriété que l'API ne permet pas de connaître.

## Credentials et reconnexion

401/token expiré suspend le connecteur, sans bloquer sync entre appareils. Révoquer/renouveler avec stockage sécurisé et message lisible. Déconnecter un tracker conserve bibliothèque et historique importé, retire credentials et futures écritures.

## Batches et retry

Valeurs initiales proposées : 100 opérations push, 200 événements pull ; adapter après mesure. Backoff exponentiel plafonné avec jitter pour transport ; respecter `Retry-After`. La reprise ne supprime jamais des opérations non acquittées. Séparer erreur permanente de schéma/droits et indisponibilité transitoire.

## Notes et listes futures

Notes : révisions complètes et variantes concurrentes ; pas de concaténation automatique de textes incompatibles. Déplacements de listes : opération `move` avec voisin avant/après, base_revision et conteneur ; serveur calcule les positions sous transaction. Déplacements concurrents incompatibles d'un même item → conflit explicable. Pas de CRDT introduit sans besoin réel.

## Cas obligatoires

| Cas | Attendu |
| --- | --- |
| Modification du PC à 10 h reçue après celle du téléphone à 11 h | Valeur de 11 h conservée |
| Réponse perdue après commit | Même opération réessayée → même résultat |
| 80 → 20 puis sync | 20 préservé |
| Téléphone très en avance | Date non fiable ne gagne pas sans contrôle |
| PC et téléphone modifient le même chapitre offline | Date de modification la plus récente gagnante, indépendamment de la réception ; dates ambiguës à spécifier |
| Écho du tracker à 80 après correction à 20 | Ignoré si identifiable comme écho, sinon revue |
| Appareil ancien revient après suppression | Tombstone ou bootstrap, pas de recréation automatique |
| Import initial tardif après correction | Baseline agrégée puis correction rejouée |
| Deux transactions serveur concurrentes | Curseur n'omet aucun commit |
